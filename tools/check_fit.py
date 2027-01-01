#!/usr/bin/env python3
"""Sweep the column through one pitch of travel and report any place where
moving parts would occupy the same space.

    python3 tools/check_fit.py                      # check the defaults (takes a few minutes)
    python3 tools/check_fit.py -D pitch=30 -D chain_gap=30
    python3 tools/check_fit.py -p zipchain.json -P "Tall 1 m"

Extra arguments are passed straight to OpenSCAD, so use the same -D overrides
(or a Customizer preset) that you plan to print.  Needs only the Python
standard library and the `openscad` command.
"""
import os
import shutil
import struct
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SCAD = os.path.join(HERE, "..", "zipchain.scad")
STEPS = 12
GROUPS = [
    ("ab", "chain A against chain B (the zip)"),
    ("aa", "neighbouring links in one chain"),
    ("sprocket", "chains against both sprockets"),
    ("cap", "cap against the top links"),
    ("housing", "chains, sprockets and gears against the plates"),
    ("guide", "column guide against the column and the housing"),
    ("coil", "stored chain against its magazine and itself"),
    ("worm", "worm, wheel and gearbox"),
    ("scissor", "scissor stabiliser against the machine and itself"),
    ("enclosure", "enclosure against everything inside it"),
]


def find_openscad():
    exe = shutil.which("openscad")
    if exe:
        return exe
    mac = "/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD"
    if os.path.exists(mac):
        return mac
    sys.exit("openscad not found on PATH")


def stl_volume(path):
    """Volume and bounding box of a binary STL."""
    with open(path, "rb") as f:
        data = f.read()
    (n,) = struct.unpack_from("<I", data, 80)
    vol = 0.0
    lo = [1e18] * 3
    hi = [-1e18] * 3
    for i in range(n):
        v = struct.unpack_from("<9f", data, 84 + i * 50 + 12)
        a, b, c = v[0:3], v[3:6], v[6:9]
        vol += (a[0] * (b[1] * c[2] - b[2] * c[1])
                - a[1] * (b[0] * c[2] - b[2] * c[0])
                + a[2] * (b[0] * c[1] - b[1] * c[0])) / 6.0
        for p in (a, b, c):
            for k in range(3):
                lo[k] = min(lo[k], p[k])
                hi[k] = max(hi[k], p[k])
    return abs(vol), lo, hi


def scad_value(exe, extra, name):
    """Ask OpenSCAD for a derived dimension."""
    with tempfile.TemporaryDirectory() as tmp:
        r = subprocess.run(
            [exe, "-o", os.path.join(tmp, "x.echo"), "-D", 'part="none"', *extra, SCAD],
            capture_output=True, text=True)
        text = r.stdout + r.stderr
        try:
            text += open(os.path.join(tmp, "x.echo")).read()
        except OSError:
            pass
    for line in text.splitlines():
        if line.startswith("ECHO:") and name + "=" in line:
            return float(line.split(name + "=")[1].split('"')[0].split()[0])
    sys.exit("could not read %s from OpenSCAD:\n%s" % (name, text[-600:]))


def main():
    extra = sys.argv[1:]
    exe = find_openscad()
    pitch = scad_value(exe, extra, "pitch")
    base = scad_value(exe, extra, "check_base")
    ext_min = scad_value(exe, extra, "ext_min")
    have = {"coil": scad_value(exe, extra, "coil") > 0,
            "worm": scad_value(exe, extra, "worm") > 0,
            "guide": scad_value(exe, extra, "guide") > 0,
            "scissor": scad_value(exe, extra, "scissor") > 0,
            "enclosure": scad_value(exe, extra, "enc") > 0}
    ext_max = scad_value(exe, extra, "ext_max")
    worst = 0.0
    with tempfile.TemporaryDirectory() as tmp:
        for key, label in GROUPS:
            group_worst = 0.0
            if not have.get(key, True):
                continue
            # The coil and the enclosure are checked with every link, from the
            # column's lowest position, where the coil is fullest.  The rest
            # happens near the sprockets and needs only a short chain.
            full = key in ("coil", "worm", "scissor", "enclosure")
            short = [] if full else ["-D", "links_per_chain=8"]
            start = ext_min if full else base
            steps = 3 if key == "enclosure" else STEPS
            # the scissors move over the whole travel, so they are checked from end to end
            exts = ([ext_min + (ext_max - ext_min) * k / 4 for k in range(5)] if key == "scissor"
                    else [start + pitch * k / steps for k in range(steps)])
            for ext in exts:
                out = os.path.join(tmp, "c.stl")
                if os.path.exists(out):
                    os.remove(out)
                r = subprocess.run(
                    [exe, "-o", out, "--export-format", "binstl",
                     "-D", 'part="check_fit"', "-D", 'check_what="%s"' % key,
                     *short, "-D", "ext_mm=%g" % ext, *extra, SCAD],
                    capture_output=True, text=True)
                if not os.path.exists(out):
                    if "empty" in r.stderr:
                        continue
                    sys.exit("OpenSCAD failed:\n" + r.stderr[-800:])
                vol, lo, hi = stl_volume(out)
                if vol > group_worst:
                    group_worst = vol
                if vol > 0.01:
                    print("  overlap %.2f mm^3 at extension %.1f, X %.1f..%.1f  Y %.1f..%.1f  Z %.1f..%.1f"
                          % (vol, ext, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
            print("%-48s %s" % (label, "clear" if group_worst <= 0.01 else "COLLIDES (%.2f mm^3)" % group_worst))
            worst = max(worst, group_worst)
    print("\nRESULT:", "nothing collides" if worst <= 0.01 else "parts collide - see above")
    sys.exit(0 if worst <= 0.01 else 1)


if __name__ == "__main__":
    main()
