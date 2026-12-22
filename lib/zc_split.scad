// ---------------------------------------------------------------------------
//  Cutting big flat parts into tiles that fit the print bed.
//
//  A side plate, the cover or a magazine plate that is larger than the bed is
//  cut along straight seams into a grid of tiles.  Dovetail keys along every
//  seam lock the tiles together in the plane of the plate, and the bolts that
//  already hold the plates in a stack hold them flat.  The seams are moved off
//  anything they must not run through: the shafts, and every bolt and screw
//  hole.  "tile" picks which piece a plate_... part shows.
//
//  Everything here works in the plate's own flat frame (x, y) and cuts
//  straight through its thickness, so each tile prints as the plate would.
// ---------------------------------------------------------------------------

sk_d    = 7 * ks;                   // how far a key reaches across its seam
sk_head = 14 * ks;                  // its widest part
sk_neck = 8 * ks;                   // and its root
sk_keep = sk_d + 3;                 // a seam stays this far from the edge of a hole
tile_lim_x = bed_x - sk_d - 2;      // longest piece that still fits with its keys
tile_lim_y = bed_y - sk_d - 2;

// Where to cut the length lo..hi so that no piece is longer than lim.  "avoid"
// is a list of [centre, half width] the seams must stay out of; a seam inside
// one moves to its nearer edge.  "even" asks for an even number of pieces, so
// that a seam falls on the middle of a symmetrical part.
function seam_nudge(p, avoid, i = 0) = i >= len(avoid) ? p
  : let (c = avoid[i][0], r = avoid[i][1])
    seam_nudge(abs(p - c) < r ? (p < c ? c - r : c + r) : p, avoid, i + 1);
function seams(lo, hi, lim, avoid = [], even = false) =
    // (a part the design does not have, such as the magazine with straight storage, can come
    // with a meaningless length: leave that whole rather than count out millions of pieces)
    let (pieces = (hi - lo) / lim, n0 = (pieces > 1 && pieces < 1000) ? ceil(pieces) : 1,
         n = (even && n0 > 1 && n0 % 2 == 1) ? n0 + 1 : n0)
    // two passes: leaving one hole's keep-out can land a seam in the next one's
    [for (i = [1:1:n - 1]) seam_nudge(seam_nudge(lo + (hi - lo) * i / n, avoid), avoid)];
function cuts(lo, hi, s) = concat([lo], s, [hi]);                       // seams, with both ends
function longest(c) = max([for (i = [0:len(c) - 2]) c[i + 1] - c[i]]);

// keys along a stretch a..b of a seam, about one every 70 mm
function key_at(a, b) = let (n = max(1, round((b - a) / (70 * ks)))) [for (q = [0:n - 1]) a + (b - a) * (q + 0.5) / n];
module seam_key_2d() {  // points along +x from a seam on x = 0
    polygon([[-eps, -sk_neck / 2], [sk_d, -sk_head / 2], [sk_d, sk_head / 2], [-eps, sk_neck / 2]]);
}
module keys_x(x, a, b) { for (y = key_at(a, b)) translate([x, y]) seam_key_2d(); }
module keys_y(y, a, b) { for (x = key_at(a, b)) translate([x, y]) rotate(90) seam_key_2d(); }

// Outline of tile (i, j) of the grid cut by xs and ys.  A tile carries the
// keys on its right and top edges and has the sockets for its left and bottom
// neighbours'.  The outside edges run well past the part, so only seams are
// trimmed for clearance.
module tile_2d(xs, ys, i, j) {
    nx = len(xs) - 1; ny = len(ys) - 1; far = 50;
    x0 = i == 0 ? xs[0] - far : xs[i];       x1 = i == nx - 1 ? xs[nx] + far : xs[i + 1];
    y0 = j == 0 ? ys[0] - far : ys[j];       y1 = j == ny - 1 ? ys[ny] + far : ys[j + 1];
    offset(delta = -fit / 2) difference() {
        union() {
            translate([x0, y0]) square([x1 - x0, y1 - y0]);
            if (i < nx - 1) keys_x(xs[i + 1], ys[j], ys[j + 1]);
            if (j < ny - 1) keys_y(ys[j + 1], xs[i], xs[i + 1]);
        }
        if (i > 0) keys_x(xs[i], ys[j], ys[j + 1]);
        if (j > 0) keys_y(ys[j], xs[i], xs[i + 1]);
    }
}
function tile_count(xs, ys) = (len(xs) - 1) * (len(ys) - 1);
// The chosen tile of the flat part given as children (h is its height), or the whole part if it fits the bed.
module tiled(xs, ys, h) {
    n = tile_count(xs, ys);
    if (n == 1) children();
    else {
        t = max(0, min(tile, n - 1));
        intersection() {
            children();
            translate([0, 0, -1]) linear_extrude(h + 2) tile_2d(xs, ys, t % (len(xs) - 1), floor(t / (len(xs) - 1)));
        }
    }
}
// bolts [x, y, ...] that fall inside each tile, as a list of counts
function tile_bolts(xs, ys, pts) = [for (j = [0:len(ys) - 2], i = [0:len(xs) - 2])
    len([for (p = pts) if (p[0] > xs[i] && p[0] < xs[i + 1] && p[1] > ys[j] && p[1] < ys[j + 1]) 1])];

// ---- the side plates and the cover --------------------------------------------
// One set of seams across (X) serves all three, so the stack's joints line up
// with its bolts.  The middle seam runs between the two chains.
hs_shaft_r = max(gear_hub_r + 0.7, shaft_d / 2 + 0.6) + sk_keep;      // clear of the widest hole at a shaft
hs_hole_r  = bolt_d / 2 + sk_keep;
hs_extra   = concat(worm_drive ? [for (p = gb_post) [p[0], p[1], 1.7 + sk_keep]]      // screws into the gearbox
                               : [[motor_pos[0], motor_pos[1], nema / 2 + sk_keep]],  // or the motor on the cover
                    // the catch's pillar and screws (a seam may cross the hole for its pinion)
                    catch_on ? concat([[c_x, c_z, c_pil_r + 3]], [for (p = c_ears) [p[0], p[1], 1.7 + sk_keep]]) : []);
hs_avoid_x = concat([[CA[0], hs_shaft_r], [-CA[0], hs_shaft_r]], [for (b = bolts) [b[0], hs_hole_r]],
                    [for (sx = [-1, 1]) [sx * plate_x / 2, 2.25 + sk_keep]], [for (p = hs_extra) [p[0], p[2]]]);
hs_avoid_z = concat([[0, hs_shaft_r]], [for (b = bolts) [b[1], hs_hole_r]], [for (p = hs_extra) [p[1], p[2]]]);
hs_xs      = cuts(-plate_x, plate_x, seams(-plate_x, plate_x, tile_lim_x, hs_avoid_x, even = true));
hs_zs      = cuts(plate_z0, plate_z1, seams(plate_z0, plate_z1, tile_lim_y, hs_avoid_z));
hs_cover_zs = cuts(cover_z0, cover_z1, seams(cover_z0, cover_z1, tile_lim_y, hs_avoid_z));
side_tiles  = tile_count(hs_xs, hs_zs);
cover_tiles = tile_count(hs_xs, hs_cover_zs);
