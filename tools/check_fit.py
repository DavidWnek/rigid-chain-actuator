#!/usr/bin/env python3
"""Sweep the column through one pitch of travel and report any place where
moving parts would occupy the same space.

    python3 tools/check_fit.py                      # check the defaults (takes a few minutes)
    python3 tools/check_fit.py -D pitch=30 -D chain_gap=30
    python3 tools/check_fit.py -p zipchain.json -P "Tall 1 m"
    python3 tools/check_fit.py --jobs 4             # run four positions at a time

Extra arguments are passed straight to OpenSCAD, so use the same -D overrides
(or a Customizer preset) that you plan to print.  Needs only the Python
standard library and the `openscad` command.
"""
from concurrent.futures import ThreadPoolExecutor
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
    ("bearings", "axles, bearings and spacers against the printed parts"),
    ("catch", "overspeed catch against the gears, the cover and the motor"),
    ("coil", "stored chain against its magazine and itself"),
    ("worm", "worm, wheel and gearbox"),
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


def take_jobs(argv):
    """Pull "--jobs N" out of the arguments; the rest go to OpenSCAD."""
    rest, jobs, i = [], 1, 0
    while i < len(argv):
        if argv[i] in ("--jobs", "-j"):
            try:
                jobs = int(argv[i + 1])
            except (IndexError, ValueError):
                sys.exit("--jobs needs a whole number")
            i += 2
        else:
            rest.append(argv[i])
            i += 1
    if jobs < 1:
        sys.exit("--jobs must be 1 or more")
    return jobs, rest


def overlap(exe, tmp, key, ext, short, extra):
    """Volume and bounding box of whatever collides in one group at one extension."""
    out = os.path.join(tmp, "%s_%.3f.stl" % (key, ext))
    r = subprocess.run(
        [exe, "-o", out, "--export-format", "binstl",
         "-D", 'part="check_fit"', "-D", 'check_what="%s"' % key,
         *short, "-D", "ext_mm=%g" % ext, *extra, SCAD],
        capture_output=True, text=True)
    if not os.path.exists(out):
        if "empty" in r.stderr:
            return 0.0, None, None
        sys.exit("OpenSCAD failed:\n" + r.stderr[-800:])
    result = stl_volume(out)
    os.remove(out)
    return result


def main():
    jobs, extra = take_jobs(sys.argv[1:])
    exe = find_openscad()
    pitch = scad_value(exe, extra, "pitch")
    base = scad_value(exe, extra, "check_base")
    ext_min = scad_value(exe, extra, "ext_min")
    have = {"coil": scad_value(exe, extra, "coil") > 0,
            "worm": scad_value(exe, extra, "worm") > 0,
            "catch": scad_value(exe, extra, "catch") > 0,
            "enclosure": scad_value(exe, extra, "enc") > 0}
    worst = 0.0
    with tempfile.TemporaryDirectory() as tmp, ThreadPoolExecutor(max_workers=jobs) as pool:
        for key, label in GROUPS:
            if not have.get(key, True):
                continue
            # The coil and the enclosure are checked with every link, from the
            # column's lowest position, where the coil is fullest.  The rest
            # happens near the sprockets and needs only a short chain.
            full = key in ("coil", "worm", "enclosure")
            short = [] if full else ["-D", "links_per_chain=8"]
            start = ext_min if full else base
            steps = 3 if key == "enclosure" else STEPS
            exts = [start + pitch * k / steps for k in range(steps)]
            results = pool.map(lambda e: overlap(exe, tmp, key, e, short, extra), exts)
            group_worst = 0.0
            for ext, (vol, lo, hi) in zip(exts, results):
                group_worst = max(group_worst, vol)
                if vol > 0.01:
                    print("  overlap %.2f mm^3 at extension %.1f, X %.1f..%.1f  Y %.1f..%.1f  Z %.1f..%.1f"
                          % (vol, ext, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
            print("%-52s %s" % (label, "clear" if group_worst <= 0.01 else "COLLIDES (%.2f mm^3)" % group_worst), flush=True)
            worst = max(worst, group_worst)
    print("\nRESULT:", "nothing collides" if worst <= 0.01 else "parts collide - see above")
    sys.exit(0 if worst <= 0.01 else 1)


if __name__ == "__main__":
    main()
