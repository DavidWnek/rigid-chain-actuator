// ---------------------------------------------------------------------------
//  Enclosure: a plain box over the housing, the gearbox and both coils, with a
//  slot in the roof for the column.  It stands on the same board as the
//  machine.
//
//  Every panel is a flat rectangle, split into tiles that fit the print bed
//  (or cut the panels from sheet of the same thickness).  Slotted strips hold
//  it together and close every seam: joining strips between tiles and corner
//  strips between panels.  Foot clips screw to the board and hold the panels
//  just clear of it, which leaves a gap for the motor cable and for air.
// ---------------------------------------------------------------------------

enc_on   = enclosure && coil;
enc_t    = enc_wall;
enc_cw   = 1.2;                     // wall of a strip
enc_sd   = 5;                       // how far a panel goes into a strip
enc_play = 0.3;
enc_lift = 3;                       // foot clips hold the panels this far off the board
enc_piece = 90;                     // strips are printed standing up, in pieces no longer than this
enc_set  = enc_t + enc_cw + enc_play;    // a panel's edge, back from the corner of the box
enc_jw   = enc_cw + 2 * enc_play;        // gap a joining strip leaves between two tiles
enc_slot_c = 2.5;                   // air round the column where it comes through the roof

// inside faces of the box
enc_x    = (enc_on ? max(-mag_left, -mag_xmin) : plate_x) + enc_clear;
// near side: room for the nuts on the plain plate, and far enough out that the
// corner clips along the roof clear the slot
enc_y0   = -max(Yo + axle_stick + enc_clear, pin_len / 2 + enc_slot_c + enc_sd + 2 * enc_cw + enc_play + 4);
enc_y1   = max(worm_drive ? gb_front + axle_stick : Yc + motor_len + motor_brake + 10,      // the axle's nut, or 10 for the motor's plug
               catch_on ? c_Yout + axle_stick : 0) + enc_clear;
enc_z0   = plate_z0;
enc_z1   = (enc_on ? max(mag_top, mag_ztop, plate_z1) : plate_z1) + enc_clear;
enc_top  = enc_z1 + enc_t;                                                // top of the roof
enc_XO   = enc_x + enc_t;
enc_YB   = enc_y0 - enc_t;
enc_YF   = enc_y1 + enc_t;

// the three kinds of panel
enc_LX = 2 * enc_XO - 2 * enc_set;                 // front, back and roof, along X
enc_LY = enc_YF - enc_YB - 2 * enc_set;            // ends and roof, along Y
enc_LZ = enc_top - enc_set - (enc_z0 + enc_lift);  // front, back and ends, upwards

function enc_fits(a, b) = (a <= bed_x && b <= bed_y) || (a <= bed_y && b <= bed_x);
function enc_tile_len(A, n) = (A - (n - 1) * enc_jw) / n;
// fewest tiles that fit the bed, then fewest rows: [columns, rows]
function enc_grid(A, B) =
    let (opts = [for (nx = [1:16], ny = [1:16]) if (enc_fits(enc_tile_len(A, nx), enc_tile_len(B, ny))) [nx * ny * 100 + ny, nx, ny]],
         best = len(opts) == 0 ? 0 : min([for (o = opts) o[0]]))
    len(opts) == 0 ? [16, 16] : [for (o = opts) if (o[0] == best) [o[1], o[2]]][0];

enc_gs = enc_grid(enc_LX, enc_LZ);                 // front and back
enc_ge = enc_grid(enc_LY, enc_LZ);                 // ends
enc_gr = enc_grid(enc_LX, enc_LY);                 // roof
function enc_tile(A, B, g) = [enc_tile_len(A, g[0]), enc_tile_len(B, g[1])];
enc_ts = enc_tile(enc_LX, enc_LZ, enc_gs);
enc_te = enc_tile(enc_LY, enc_LZ, enc_ge);
enc_tr = enc_tile(enc_LX, enc_LY, enc_gr);
function enc_tile_at(t, i, j) = [i * (t[0] + enc_jw), j * (t[1] + enc_jw)];

// the slot, in the roof panel's own coordinates [x0, y0, x1, y1]
enc_slot = let (hx = w / 2 + max(r_e, roller_od / 2) + enc_slot_c, hy = pin_len / 2 + enc_slot_c, ox = enc_LX / 2, oy = -(enc_YB + enc_set))
    [ox - hx, oy - hy, ox + hx, oy + hy];
function enc_hits_slot(x0, y0, x1, y1) = x0 < enc_slot[2] && x1 > enc_slot[0] && y0 < enc_slot[3] && y1 > enc_slot[1];
function enc_roof_slotted(i, j) = let (o = enc_tile_at(enc_tr, i, j))
    enc_hits_slot(o[0], o[1], o[0] + enc_tr[0], o[1] + enc_tr[1]);
// roof tiles are numbered along X, then along Y
enc_roof_n      = enc_gr[0] * enc_gr[1];
enc_roof_slots  = [for (k = [0:enc_roof_n - 1]) if (enc_roof_slotted(k % enc_gr[0], floor(k / enc_gr[0]))) k];
enc_roof_plain  = [for (k = [0:enc_roof_n - 1]) if (!enc_roof_slotted(k % enc_gr[0], floor(k / enc_gr[0]))) k];

// ---- lowest position of the column -----------------------------------------
// With the enclosure on, the cap stops just above the roof and plugs the slot.
ext_min = enc_on ? max(ext_min0, enc_top + 1 - cap_top) : ext_min0;
travel  = ext_max - ext_min;
ext_now = lerp(ext_min, ext_max, animate ? (1 - abs(1 - 2 * $t)) : extend);

// ---- panels -------------------------------------------------------------------
module enc_flat(size) { linear_extrude(enc_t) offset(r = 1) offset(delta = -1) square(size); }
module enc_roof_tile(k, in_place = false) {
    i = k % enc_gr[0]; j = floor(k / enc_gr[0]);
    o = enc_tile_at(enc_tr, i, j);
    translate(in_place ? o : [0, 0]) linear_extrude(enc_t) difference() {
        offset(r = 1) offset(delta = -1) square(enc_tr);
        translate(-o) offset(r = 2) offset(delta = -2)
            translate([enc_slot[0], enc_slot[1]]) square([enc_slot[2] - enc_slot[0], enc_slot[3] - enc_slot[1]]);
    }
}

// where each panel's own frame sits in the machine: [x, y] in the panel, z through it
module enc_at(kind) {
    x0 = -enc_XO + enc_set; y0 = enc_YB + enc_set; z0 = enc_z0 + enc_lift;
    if (kind == "near")       translate([x0, enc_y0, z0]) rotate([90, 0, 0]) children();
    else if (kind == "far")   translate([x0, enc_YF, z0]) rotate([90, 0, 0]) children();
    else if (kind == "left")  translate([-enc_XO, y0, z0]) rotate([90, 0, 90]) children();
    else if (kind == "right") translate([enc_x, y0, z0]) rotate([90, 0, 90]) children();
    else if (kind == "roof")  translate([x0, y0, enc_z1]) children();
}
function enc_kind_grid(kind) = kind == "roof" ? enc_gr : (kind == "left" || kind == "right") ? enc_ge : enc_gs;
function enc_kind_tile(kind) = kind == "roof" ? enc_tr : (kind == "left" || kind == "right") ? enc_te : enc_ts;

// ---- strips ------------------------------------------------------------------
// Each is drawn as a section and extruded; z runs along the joint.
module enc_join_2d() {
    tt = enc_t + enc_play;
    difference() {
        translate([-(enc_sd + enc_cw / 2), -(tt / 2 + enc_cw)]) square([2 * enc_sd + enc_cw, tt + 2 * enc_cw]);
        for (m = [0, 1]) mirror([m, 0]) translate([enc_cw / 2, -tt / 2]) square([enc_sd + 1, tt]);
    }
}
// One panel runs along +x with its outer face on y = 0, the other along +y with its outer face on x = 0.
module enc_corner_2d() {
    tt = enc_t + enc_play; c = enc_cw; s = enc_t + 2 * c;
    difference() {
        union() {
            translate([-c, -c]) square([s + enc_sd, s]);
            translate([-c, -c]) square([s, s + enc_sd]);
        }
        translate([enc_t + c, -enc_play / 2]) square([enc_sd + 1, tt]);
        translate([-enc_play / 2, enc_t + c]) square([tt, enc_sd + 1]);
    }
}
module enc_join(l)   { linear_extrude(l, center = true) enc_join_2d(); }
module enc_corner(l) { linear_extrude(l, center = true) enc_corner_2d(); }
enc_join_area   = (2 * enc_sd + enc_cw) * (enc_t + enc_play + 2 * enc_cw) - 2 * enc_sd * (enc_t + enc_play);
enc_corner_area = (enc_t + 2 * enc_cw) * (enc_t + 2 * enc_cw + 2 * enc_sd) - 2 * enc_sd * (enc_t + enc_play);

// Foot clip, as it stands: x along the wall, y outwards from the panel's outer face, z up from the board.
enc_fw = 2; enc_fd = 8; enc_fl = 30; enc_foot_tab = 14;
module enc_foot() {
    tt = enc_t + enc_play; c = enc_fw;
    difference() {
        union() {
            translate([-enc_fl / 2, -(enc_t + c), 0]) cube([enc_fl, enc_t + 2 * c, enc_lift + enc_fd]);
            translate([-enc_fl / 2, 0, 0]) cube([enc_fl, c + enc_foot_tab, enc_lift]);
        }
        translate([-enc_fl / 2 - 1, -enc_t - enc_play / 2, enc_lift]) cube([enc_fl + 2, tt, enc_fd + 1]);
        translate([0, c + enc_foot_tab / 2, -1]) cylinder(d = 4.5, h = enc_lift + 2);
    }
}

// an edge of length L, covered end to end by equal pieces: [[centre, length], ...]
function enc_pieces(L) = let (n = max(1, ceil(L / enc_piece))) [for (k = [0:n - 1]) [L * (k + 0.5) / n, L / n]];
function enc_spread(L, n) = [for (k = [0:n - 1]) L * (k + 0.5) / n];

// joining strips of one panel, in its own frame: [x, y, along_y, length]
function enc_joins(g, t) = concat(
    [for (i = [0:1:g[0] - 2], j = [0:1:g[1] - 1], q = enc_pieces(t[1]))
        [(i + 1) * (t[0] + enc_jw) - enc_jw / 2, j * (t[1] + enc_jw) + q[0], true, q[1]]],
    [for (j = [0:1:g[1] - 2], i = [0:1:g[0] - 1], q = enc_pieces(t[0]))
        [i * (t[0] + enc_jw) + q[0], (j + 1) * (t[1] + enc_jw) - enc_jw / 2, false, q[1]]]);
enc_joins_s = enc_joins(enc_gs, enc_ts);
enc_joins_e = enc_joins(enc_ge, enc_te);
// roof strips keep out of the slot
enc_joins_r = [for (q = enc_joins(enc_gr, enc_tr))
    let (hx = q[2] ? enc_sd + 2 : q[3] / 2, hy = q[2] ? q[3] / 2 : enc_sd + 2)
    if (!enc_hits_slot(q[0] - hx, q[1] - hy, q[0] + hx, q[1] + hy)) q];
function enc_kind_joins(kind) = kind == "roof" ? enc_joins_r : (kind == "left" || kind == "right") ? enc_joins_e : enc_joins_s;

enc_cz = enc_pieces(enc_LZ);        // corner strips up the four corners
enc_cx = enc_pieces(enc_LX);        // along the roof, front and back
enc_cy = enc_pieces(enc_LY);        // along the roof, at the ends
enc_fx = [for (v = enc_spread(enc_LX, max(2, round(enc_LX / 160)))) -enc_LX / 2 + v];           // foot clips, front and back
enc_fy = [for (v = enc_spread(enc_LY, max(1, round(enc_LY / 160)))) enc_YB + enc_set + v];      // foot clips, ends

// every strip the box needs, by length, for the two print plates
enc_corner_lens = concat([for (k = [1:4], q = enc_cz) q[1]], [for (k = [1:2], q = enc_cx) q[1]], [for (k = [1:2], q = enc_cy) q[1]]);
enc_join_lens   = concat([for (k = [1:2], q = enc_joins_s) q[3]], [for (k = [1:2], q = enc_joins_e) q[3]], [for (q = enc_joins_r) q[3]]);
enc_n_foot      = 2 * len(enc_fx) + 2 * len(enc_fy);
// (as a dot product: adding them up one call at a time runs out of stack in the browser when there are many strips)
function enc_sum(v) = len(v) == 0 ? 0 : v * [for (x = v) 1];
enc_volume = enc_t * (2 * enc_LX * enc_LZ + 2 * enc_LY * enc_LZ + enc_LX * enc_LY)
           + enc_corner_area * enc_sum(enc_corner_lens) + enc_join_area * enc_sum(enc_join_lens);   // mm3

module enc_strip_plate(lens, corner) {
    n = len(lens);
    cols = max(1, ceil(sqrt(n) * (corner ? 1 : 0.75)));
    dx = (corner ? enc_t + 2 * enc_cw + enc_sd : 2 * enc_sd + enc_cw) + 7;
    dy = (corner ? enc_t + 2 * enc_cw + enc_sd : enc_t + enc_play + 2 * enc_cw) + 7;
    for (k = [0:1:n - 1]) translate([(k % cols) * dx, floor(k / cols) * dy, 0])
        linear_extrude(lens[k]) { if (corner) enc_corner_2d(); else enc_join_2d(); }
}
module enc_feet_plate() {
    for (k = [0:1:enc_n_foot - 1]) translate([(k % 4) * (enc_fl + 6), floor(k / 4) * (enc_t + 2 * enc_fw + enc_foot_tab + 6), 0]) enc_foot();
}

// ---- the box in place ---------------------------------------------------------
module enc_panel(kind) {
    g = enc_kind_grid(kind); t = enc_kind_tile(kind);
    enc_at(kind) {
        for (i = [0:g[0] - 1], j = [0:g[1] - 1])
            if (kind == "roof") enc_roof_tile(i + j * g[0], true); else translate(enc_tile_at(t, i, j)) enc_flat(t);
        for (q = enc_kind_joins(kind)) translate([q[0], q[1], enc_t / 2])
            rotate(q[2] ? [90, 0, 0] : [90, 0, 90]) enc_join(q[3]);
    }
}
// strips and feet that belong to the near (sy = -1) or far (sy = 1) side of the box
module enc_side_fittings(sy) {
    Y = sy < 0 ? enc_YB : enc_YF;
    for (sx = [-1, 1], q = enc_cz) translate([sx * enc_XO, Y, enc_z0 + enc_lift + q[0]])
        mirror([sx > 0 ? 1 : 0, 0, 0]) mirror([0, sy > 0 ? 1 : 0, 0]) enc_corner(q[1]);
    for (q = enc_cx) translate([-enc_LX / 2 + q[0], Y, enc_top]) mirror([0, sy > 0 ? 1 : 0, 0]) rotate([0, 90, 0]) enc_corner(q[1]);
    for (x = enc_fx) translate([x, Y, enc_z0]) rotate([0, 0, sy < 0 ? 180 : 0]) enc_foot();
}
module enc_end_fittings() {
    for (sx = [-1, 1]) mirror([sx > 0 ? 1 : 0, 0, 0]) {
        for (q = enc_cy) translate([-enc_XO, enc_YB + enc_set + q[0], enc_top]) rotate([0, 0, -90]) rotate([0, 90, 0]) enc_corner(q[1]);
        for (y = enc_fy) translate([-enc_XO, y, enc_z0]) rotate([0, 0, 90]) enc_foot();
    }
}
// near = the plain-plate side, which is the side the default view looks at
module enc_near() { enc_panel("near"); enc_side_fittings(-1); }
module enc_rest() {
    enc_panel("far"); enc_panel("left"); enc_panel("right"); enc_panel("roof");
    enc_side_fittings(1); enc_end_fittings();
}
