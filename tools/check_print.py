#!/usr/bin/env python3
"""Slice every print plate and report what would need support material.

    python3 tools/check_print.py                      # check the defaults
    python3 tools/check_print.py -D pitch=30 -D chain_gap=30
    python3 tools/check_print.py -p zipchain.json -P "Tall 1 m"
    python3 tools/check_print.py --stl some.stl       # check a file as it lies

Each plate is cut into layers the way a slicer would.  Plastic in one layer
that has nothing under it in the layer below is then sorted into

  bridge   - a straight run with something to rest on at both ends, no longer
             than --bridge mm.  A printer lays these in mid air.
  support  - everything else: it would droop or fall without support.

A design passes when no plate has more than --allow mm2 of the second kind.

Extra arguments are passed straight to OpenSCAD.  Needs numpy and the
`openscad` command.
"""
import argparse
import math
import os
import shutil
import subprocess
import sys
import tempfile

try:
    import numpy as np
except ImportError:
    sys.exit("check_print.py needs numpy:  python3 -m pip install numpy")

HERE = os.path.dirname(os.path.abspath(__file__))
SCAD = os.path.join(HERE, "..", "zipchain.scad")

BRIDGE_STEP = 15        # bridge directions tried, degrees apart
SPECK = 0.15            # mm2: smaller unsupported patches are rounding noise


# ---- mesh -> layers ----------------------------------------------------------

def load_stl(path):
    """Triangles of a binary STL as an (n, 3, 3) array."""
    with open(path, "rb") as f:
        data = f.read()
    if len(data) < 84:
        raise ValueError("%s is not a binary STL" % path)
    n = int(np.frombuffer(data, "<u4", 1, 80)[0])
    if len(data) < 84 + 50 * n:
        raise ValueError("%s is cut short" % path)
    rec = np.frombuffer(data, np.dtype([("n", "<f4", 3), ("v", "<f4", (3, 3)), ("a", "<u2")]), n, 84)
    return rec["v"].astype(np.float64)


def slice_segments(tri, z):
    """Where the plane at height z cuts the mesh: an (m, 2, 2) array of segments."""
    above = tri[:, :, 2] > z
    cnt = above.sum(axis=1)
    t = tri[(cnt == 1) | (cnt == 2)]
    if len(t) == 0:
        return np.zeros((0, 2, 2))
    a = t[:, :, 2] > z
    # the corner that is alone on its side of the plane
    lone = np.where(a.sum(axis=1) == 1, a.argmax(axis=1), (~a).argmax(axis=1))
    idx = np.arange(len(t))
    p0 = t[idx, lone]
    out = []
    for k in (1, 2):
        p = t[idx, (lone + k) % 3]
        f = (z - p0[:, 2]) / (p[:, 2] - p0[:, 2])
        out.append(p0[:, :2] + (p[:, :2] - p0[:, :2]) * f[:, None])
    return np.stack(out, axis=1)


def fill(seg, x0, y0, nx, ny, px):
    """Even-odd fill of a set of closed outlines: True where there is plastic."""
    grid = np.zeros((ny, nx + 1), np.int32)
    if len(seg) == 0:
        return grid[:, :nx].astype(bool)
    ya, yb = seg[:, 0, 1], seg[:, 1, 1]
    lo, hi = np.minimum(ya, yb), np.maximum(ya, yb)
    # rows whose centre line each segment crosses
    j0 = np.ceil((lo - y0) / px - 0.5).astype(np.int64)
    j1 = np.ceil((hi - y0) / px - 0.5).astype(np.int64)      # exclusive
    j0 = np.clip(j0, 0, ny)
    j1 = np.clip(j1, 0, ny)
    n = np.maximum(j1 - j0, 0)
    which = np.repeat(np.arange(len(seg)), n)
    if len(which) == 0:
        return grid[:, :nx].astype(bool)
    first = np.repeat(np.cumsum(n) - n, n)
    row = np.repeat(j0, n) + (np.arange(len(which)) - first)
    yc = y0 + (row + 0.5) * px
    s = seg[which]
    dy = s[:, 1, 1] - s[:, 0, 1]
    x = s[:, 0, 0] + (yc - s[:, 0, 1]) * (s[:, 1, 0] - s[:, 0, 0]) / np.where(dy == 0, 1, dy)
    col = np.clip(np.ceil((x - x0) / px - 0.5).astype(np.int64), 0, nx)
    np.add.at(grid, (row, col), 1)
    return (np.cumsum(grid, axis=1)[:, :nx] & 1).astype(bool)


def grow(mask, r):
    """Dilate by about r pixels (alternating plus and square shapes: an octagon)."""
    m = mask
    for i in range(r):
        n = m.copy()
        n[1:, :] |= m[:-1, :]
        n[:-1, :] |= m[1:, :]
        n[:, 1:] |= m[:, :-1]
        n[:, :-1] |= m[:, 1:]
        if i % 2:
            n[1:, 1:] |= m[:-1, :-1]
            n[1:, :-1] |= m[:-1, 1:]
            n[:-1, 1:] |= m[1:, :-1]
            n[:-1, :-1] |= m[1:, 1:]
        m = n
    return m


# ---- unsupported patches -------------------------------------------------------

def runs_of(mask):
    """Horizontal runs of True: arrays row, first column, last column."""
    pad = np.zeros((mask.shape[0], mask.shape[1] + 2), bool)
    pad[:, 1:-1] = mask
    r0, c0 = np.nonzero(pad[:, 1:] & ~pad[:, :-1])
    r1, c1 = np.nonzero(pad[:, :-1] & ~pad[:, 1:])
    return r0, c0, c1 - 1


def patches(mask):
    """Connected patches of a mask, as lists of (row, first, last) runs."""
    row, a, b = runs_of(mask)
    n = len(row)
    parent = list(range(n))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    starts = np.searchsorted(row, np.arange(mask.shape[0] + 1))
    for r in range(mask.shape[0] - 1):
        i, i_end = starts[r], starts[r + 1]
        j, j_end = starts[r + 1], starts[r + 2]
        while i < i_end and j < j_end:
            if a[i] <= b[j] + 1 and a[j] <= b[i] + 1:       # touching, corners count
                ri, rj = find(i), find(j)
                if ri != rj:
                    parent[ri] = rj
            if b[i] < b[j]:
                i += 1
            else:
                j += 1
    groups = {}
    for i in range(n):
        groups.setdefault(find(i), []).append((int(row[i]), int(a[i]), int(b[i])))
    return list(groups.values())


def turn(img, deg):
    """Rotate a small class image about its centre, nearest pixel, no holes."""
    h, w = img.shape
    d = int(math.ceil(math.hypot(h, w))) + 2
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    yy, xx = np.mgrid[0:d, 0:d]
    u, v = xx - (d - 1) / 2, yy - (d - 1) / 2
    sx = np.rint(c * u + s * v + (w - 1) / 2).astype(np.int64)
    sy = np.rint(-s * u + c * v + (h - 1) / 2).astype(np.int64)
    ok = (sx >= 0) & (sx < w) & (sy >= 0) & (sy < h)
    out = np.zeros((d, d), img.dtype)
    out[ok] = img[sy[ok], sx[ok]]
    return out


def bridge_split(cls, px, bridge_max):
    """Best way to bridge one patch.

    cls: 0 air, 1 plastic that is held up, 2 the patch.
    Returns (pixels that still need support, longest bridge in mm).
    """
    total = int((cls == 2).sum())
    best = (total, 0.0)
    for deg in range(0, 180, BRIDGE_STEP):
        img = cls if deg == 0 else turn(cls, deg)
        row, a, b = runs_of(img == 2)
        if len(row) == 0:
            continue
        pad = np.zeros((img.shape[0], img.shape[1] + 2), img.dtype)
        pad[:, 1:-1] = img
        length = (b - a + 1) * px
        held = (pad[row, a] == 1) & (pad[row, b + 2] == 1) & (length <= bridge_max)
        left = int((b - a + 1)[~held].sum())
        # rotating changes the pixel count a little; scale back to the patch
        left = int(round(left * total / max(1, int((b - a + 1).sum()))))
        span = float(length[held].max()) if held.any() else 0.0
        if left < best[0] or (left == best[0] and span < best[1]):
            best = (left, span)
        if best[0] == 0 and deg >= 90:
            break
    return best


def check_mesh(tri, layer=0.2, px=0.05, angle=45.0, bridge_max=12.0):
    """Slice a mesh that lies on the bed as given.  Returns a dict of findings."""
    tri = tri.copy()
    lo, hi = tri.reshape(-1, 3).min(axis=0), tri.reshape(-1, 3).max(axis=0)
    tri[:, :, 2] -= lo[2]
    x0, y0 = lo[0] - 4 * px, lo[1] - 4 * px
    nx = int(math.ceil((hi[0] - lo[0]) / px)) + 8
    ny = int(math.ceil((hi[1] - lo[1]) / px)) + 8
    # one pixel of slack on the overhang a layer may make, for rounding
    reach = int(math.ceil(layer * math.tan(math.radians(angle)) / px)) + 1
    speck = max(2, int(SPECK / (px * px)))
    n_layers = max(1, int(math.ceil((hi[2] - lo[2]) / layer - 1e-6)))

    support = 0.0
    bridged = 0.0
    longest = 0.0
    spots = []          # (area, z, x, y) of patches that need support
    prev = None
    for k in range(n_layers):
        z = (k + 0.5) * layer + 1e-5
        cur = fill(slice_segments(tri, z), x0, y0, nx, ny, px)
        if prev is not None:
            held = cur & grow(prev, reach)
            loose = cur & ~held
            if loose.any():
                for runs in patches(loose):
                    size = sum(b - a + 1 for _, a, b in runs)
                    if size < speck:
                        continue
                    r_lo = min(r for r, _, _ in runs)
                    r_hi = max(r for r, _, _ in runs)
                    c_lo = min(a for _, a, _ in runs)
                    c_hi = max(b for _, _, b in runs)
                    m = 2
                    ys, xs = max(0, r_lo - m), max(0, c_lo - m)
                    cls = held[ys:r_hi + m + 1, xs:c_hi + m + 1].astype(np.uint8)
                    for r, a, b in runs:
                        cls[r - ys, a - xs:b - xs + 1] = 2
                    left, span = bridge_split(cls, px, bridge_max)
                    longest = max(longest, span)
                    bridged += (size - left) * px * px
                    if left >= speck:
                        area = left * px * px
                        support += area
                        spots.append((area, k * layer,
                                      x0 + (c_lo + c_hi + 1) / 2 * px, y0 + (r_lo + r_hi + 1) / 2 * px))
        prev = cur
    spots.sort(reverse=True)
    return {"support": support, "bridged": bridged, "longest": longest, "spots": spots,
            "size": (hi - lo).tolist()}


# ---- the plates ----------------------------------------------------------------

def find_openscad():
    exe = shutil.which("openscad")
    if exe:
        return exe
    mac = "/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD"
    if os.path.exists(mac):
        return mac
    sys.exit("openscad not found on PATH")


def design_info(exe, extra):
    """The option flags from the first line of the model's report."""
    with tempfile.TemporaryDirectory() as tmp:
        r = subprocess.run([exe, "-o", os.path.join(tmp, "x.echo"), "-D", 'part="none"', *extra, SCAD],
                           capture_output=True, text=True)
        text = r.stdout + r.stderr
        try:
            text += open(os.path.join(tmp, "x.echo")).read()
        except OSError:
            pass
    for line in text.splitlines():
        if "pitch=" in line and "coil=" in line:
            words = line.replace('"', " ").split()
            return {w.split("=")[0]: float(w.split("=")[1]) for w in words if "=" in w}
    sys.exit("could not read the design from OpenSCAD:\n" + text[-600:])


def plate_list(info):
    """Every plate with a shape worth slicing, as (name, part, extra OpenSCAD arguments).

    The enclosure's panels are flat sheets.  A plate that the model has cut into
    tiles to fit the bed is checked tile by tile.
    """
    def tiles(part, key):
        n = int(info.get(key, 1))
        if n <= 1:
            return [(part, part, [])]
        return [("%s_%d" % (part, t), part, ["-D", "tile=%d" % t]) for t in range(n)]

    parts = ["link_A", "cap", "top", "sprocket", "gear", "spacers"]
    parts += ["worm", "worm_wheel", "gearbox"] if info.get("worm") else ["pinion"]
    parts += ["catch", "catch_case"] if info.get("catch") else []
    jobs = [(p, p, []) for p in parts]
    jobs += tiles("side_drive", "side_tiles") + tiles("side_plain", "side_tiles") + tiles("cover", "cover_tiles")
    jobs += tiles("magazine", "mag_tiles") if info.get("coil") else [("rail", "rail", [])]
    if info.get("enc"):
        jobs += [("enc_corners", "enc_corners", []), ("enc_feet", "enc_feet", [])]
        if info.get("joins", 0) > 0:
            jobs += [("enc_joins", "enc_joins", [])]
    return jobs


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0], add_help=True)
    ap.add_argument("--stl", nargs="+", metavar="FILE", help="check these STL files instead of the model")
    ap.add_argument("--layer", type=float, default=0.2, help="layer height, mm (default 0.2)")
    ap.add_argument("--angle", type=float, default=45.0, help="steepest overhang that prints, degrees from upright (default 45)")
    ap.add_argument("--bridge", type=float, default=12.0, help="longest bridge that prints, mm (default 12)")
    ap.add_argument("--allow", type=float, default=2.0, help="unsupported area to let pass on one plate, mm2 (default 2)")
    ap.add_argument("--px", type=float, default=0.05, help="grid size, mm (default 0.05)")
    args, extra = ap.parse_known_args()
    if min(args.layer, args.px, args.bridge) <= 0 or not 0 < args.angle < 90:
        ap.error("layer, px and bridge must be positive, and angle between 0 and 90")

    jobs = []           # (name, path)
    tmp = None
    if args.stl:
        jobs = [(os.path.splitext(os.path.basename(p))[0], p) for p in args.stl]
    else:
        exe = find_openscad()
        tmp = tempfile.TemporaryDirectory()
        for name, part, more in plate_list(design_info(exe, extra)):
            out = os.path.join(tmp.name, name + ".stl")
            r = subprocess.run([exe, "-o", out, "--export-format", "binstl",
                                "-D", 'part="plate_%s"' % part, *extra, *more, SCAD],
                               capture_output=True, text=True)
            if not os.path.exists(out):
                sys.exit("OpenSCAD failed on plate_%s:\n%s" % (name, r.stderr[-800:]))
            jobs.append((name, out))

    print("%-14s %7s %10s %10s %9s" % ("plate", "height", "support", "bridged", "longest"))
    print("%-14s %7s %10s %10s %9s" % ("", "mm", "mm2", "mm2", "mm"))
    bad = []
    for name, path in jobs:
        try:
            res = check_mesh(load_stl(path), args.layer, args.px, args.angle, args.bridge)
        except (OSError, ValueError) as e:
            sys.exit(str(e))
        fail = res["support"] > args.allow
        print("%-14s %7.1f %10.1f %10.1f %9.1f  %s" % (name, res["size"][2], res["support"], res["bridged"],
                                                      res["longest"], "NEEDS SUPPORT" if fail else "ok"))
        if fail:
            bad.append(name)
            for area, z, x, y in res["spots"][:4]:
                print("    %6.1f mm2 at height %.1f, near x %.1f  y %.1f" % (area, z, x, y))
    if tmp:
        tmp.cleanup()
    print("\nRESULT:", "prints without support" if not bad else "needs support: " + ", ".join(bad))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
