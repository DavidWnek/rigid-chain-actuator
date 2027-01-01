// ---------------------------------------------------------------------------
//  Scissor stabiliser: keeps a platform on top of the column level.
//
//  Nothing in the machine changes.  A square frame stands on four legs over
//  the machine, on the same board, clear of the enclosure.  A second frame is
//  carried by the column's top plate.  Between them, on each of the four
//  sides, runs a stack of scissor links.  The column still does all the
//  lifting; the scissors only follow it.
//
//  One end of each stack is pinned to its rail and the other slides in a slot,
//  at the bottom and at the top, so a stack holds its top rail parallel to its
//  bottom rail in its own plane and is weak across it.  Two sides hold the
//  platform one way and the other two the other way.
//
//  The rails that run along Y sit sc_step lower than the ones along X, top and
//  bottom alike, so the screws that cross inside a corner post pass each other.
//
//  A folded stack is taller than the gap between the machine and the top plate,
//  so the top frame rides above the top plate on two bridges and no travel is
//  lost.  The platform goes on the top frame.
//
//  Frames of reference
//    ring : x, y from the centre of the frames (the column, moved along Y by
//           sc_y0 if a leg would otherwise stand in the enclosure), z global
//    side : s along a rail, o outwards from the frame, z up from the rail's
//           pin line.  side_at(i) puts side i in the ring.
// ---------------------------------------------------------------------------

sc_on    = scissors;
sc_d     = 3;                        // pivots are M3 screws
sc_free  = sc_d + 0.4;               // a hole a screw turns or slides in
sc_pilot = sc_d - 0.3;               // a hole a screw cuts its own thread in
sc_b     = 14;                       // arm width
sc_t     = 6;                        // arm thickness
sc_rt    = 8;                        // rail thickness
sc_rh    = 18;                       // rail height; the pin line is half way up
sc_post  = 20;                       // corner posts and legs, square
sc_boss  = 5;                        // the arms stand this far off a rail, which leaves room for nuts
sc_gap   = 0.25;                     // air between layers
sc_step  = 6;                        // the Y rails sit this much lower than the X rails
sc_pin_u = 15;                       // fixed pin, in from the end of its rail
sc_notch = 0;                        // a bridge's chord runs under the top Y rails
sc_lug   = 4;                        // and a lug on it screws to the inner face of each
sc_lug_z = 4.5;                      // that screw, above the underside of the rail
sc_ch    = 8;                        // bridge members

sc_len   = scissor_bed - 4;                          // longest part: a bridge
sc_xc    = (sc_len - 2 * sc_rt) / 2;                 // centre to the inner face of a rail
sc_L     = scissor_arm > 0 ? scissor_arm : 2 * sc_xc - sc_pin_u - sc_post - 4;   // arm, end pin to end pin
sc_hmin  = sc_b + 1.5;                               // height of one stage, folded
sc_n     = max(1, ceil(travel / (sc_L * sin(scissor_max_angle) - sc_hmin)));     // stages
sc_blk_h = sc_rh + sc_step;                          // height of a corner

// the machine's highest point, and how far it reaches along Y
sc_roof  = enc_on ? enc_top + enc_cw
         : max(plate_z1 + (guide_on ? gd_h : 0), coil ? max(mag_top, mag_ztop) : 0);
sc_yfar  = enc_on ? enc_YF + enc_cw : (worm_drive ? gb_front : Yc + motor_len + 10);
sc_ynear = enc_on ? enc_YB - enc_cw : -Yo - 4;
sc_y0    = max(0, sc_yfar + 2 - (sc_xc - sc_post));  // the far legs must clear the machine
sc_z0    = sc_roof + 3;                              // underside of the bottom frame
sc_zx    = sc_z0 + sc_step + sc_rh / 2;              // pin line of the bottom X rails
sc_zy    = sc_z0 + sc_rh / 2;                        // and of the bottom Y rails
sc_leg_l = sc_z0 + sc_blk_h - plate_z0;

// the top frame.  sc_Hc is the height of a bridge, from the top plate's top
// face to the top of its chord, which the top Y rails rest on.
sc_zp0   = ext_min + cap_top + top_h;                // top face of the top plate, column down
sc_Hc    = max(sc_ch, sc_z0 + sc_n * sc_hmin + sc_notch - sc_zp0);
sc_h0    = (sc_zp0 + sc_Hc - sc_notch - sc_z0) / sc_n;       // height of a stage, column down
function sc_h(e)    = sc_h0 + (e - ext_min) / sc_n;
function sc_ang(e)  = asin(min(1, sc_h(e) / sc_L));
function sc_rise(e) = sc_n * sc_h(e);                        // top frame above the bottom frame
sc_amin  = sc_ang(ext_min);
sc_amax  = sc_ang(ext_max);
sc_top_h = sc_Hc - sc_notch + sc_blk_h;              // top of the top frame above the top plate

// along a rail
sc_sf    = -sc_xc + sc_pin_u;                        // fixed pin
sc_s0    = sc_sf + sc_L * cos(min(89, sc_amax + 2)); // the slot, end to end
sc_s1    = sc_sf + sc_L * cos(max(0.5, sc_amin - 1.5));
// layers, outwards from the frame's centre line
sc_o0    = sc_xc + sc_rt;                            // outer face of a rail
sc_o1    = sc_o0 + sc_boss + sc_gap;                 // inner face of the arms that slope up from the fixed end
sc_o2    = sc_o1 + sc_t + sc_gap;                    // and of the arms that slope the other way
// where the top plate's mounting holes are, which is where the bridges go
sc_hole  = top_bc * cos(45);
sc_brs   = [sc_hole - sc_y0, -sc_hole - sc_y0];      // the bridges, along a Y rail
sc_arms  = 8 * sc_n;

// [x, y] in a flat sketch becomes [s, z]; extruded outwards from o0 to o0 + h
module sc_out(o0, h) { translate([0, o0 + h, 0]) rotate([90, 0, 0]) linear_extrude(h) children(); }
// a hole that lies on its side in the print: turn says which way its roof points
module sc_tear(d, h, turn, center = false) { linear_extrude(h, center = center) teardrop_2d(d, turn); }
module sc_slot_2d(d) { hull() for (s = [sc_s0, sc_s1]) translate([s, 0]) circle(d = d); }

// ---- arm ----------------------------------------------------------------------
// As printed.  The same part everywhere.
module sc_arm() {
    linear_extrude(sc_t) difference() {
        hull() for (x = [-1, 1]) translate([x * sc_L / 2, 0]) circle(d = sc_b);
        for (x = [-1, 0, 1]) translate([x * sc_L / 2, 0]) circle(d = sc_free);
    }
}
// in a side's frame: centre at [s, z], sloping up by ang, on layer o
module sc_arm_at(s, z, ang, o) {
    translate([s, o + sc_t, z]) rotate([90, 0, 0]) rotate(ang) translate([0, 0, 0]) sc_arm();
}
// a ring that keeps an outer arm off the rail where there is no inner arm under it
module sc_spacer(h = sc_t + sc_gap) {
    linear_extrude(h) difference() { circle(d = 9); circle(d = sc_free); }
}

// ---- rail ---------------------------------------------------------------------
// In a side's frame, z = 0 on its pin line.  The same part for all eight.
module sc_rail_placed() {
    difference() {
        union() {
            sc_out(sc_xc, sc_rt) translate([-sc_xc, -sc_rh / 2]) square([2 * sc_xc, sc_rh]);
            // lands the arms run on
            sc_out(sc_o0 - eps, sc_boss + eps) { translate([sc_sf, 0]) circle(d = 9); sc_slot_2d(9); }
        }
        sc_out(sc_xc - 1, sc_rt + sc_boss + 2) { translate([sc_sf, 0]) circle(d = sc_free); sc_slot_2d(sc_free); }
        // threads for the screws that come through the posts: both rows, so one rail serves X and Y
        for (e = [-1, 1], u = [5, 15], z = [-sc_step, sc_step])
            translate([e * (sc_xc - u), sc_xc - 1, z]) rotate([-90, 0, 0]) cylinder(d = sc_pilot, h = 7);
        // threads for the screws through the bridges' lugs (top Y rails only)
        for (s = sc_brs) translate([s, sc_xc - 1, -sc_rh / 2 + sc_lug_z]) rotate([-90, 0, 0]) cylinder(d = sc_pilot, h = 7);
    }
}
// as printed: inner face down, lands up
module sc_rail() { translate([0, 0, -sc_xc]) rotate([90, 0, 0]) sc_rail_placed(); }

// ---- corner post ----------------------------------------------------------------
// In its own frame: the outer corner on the z axis, the post in +x +y, z = 0 at
// the underside of a frame.  down is how far it goes on below that: the legs.
// It is the same seen from either side, so one print serves all four corners.
module sc_post_placed(down = 0) {
    tx = down > 0 ? 0 : 90;          // a leg prints lying on its y = 0 face, a block standing up
    p = sc_post;
    zx = sc_step + sc_rh / 2;  zy = sc_rh / 2;
    difference() {
        translate([0, 0, -down]) cube([p, p, sc_blk_h + down]);
        for (u = [5, 15]) {
            // screws into the X rail (on the y = 0 face) and into the Y rail (on the x = 0 face)
            translate([u, -1, zx + sc_step]) rotate([-90, 0, 0]) sc_tear(sc_free, p + 2, 180);
            translate([-1, u, zy - sc_step]) rotate([0, 90, 0]) sc_tear(sc_free, p + 2, tx);
            // threads for the fixed pivots
            translate([u, -1, zx]) rotate([-90, 0, 0]) sc_tear(sc_pilot, 13, 180);
            translate([-1, u, zy]) rotate([0, 90, 0]) sc_tear(sc_pilot, 13, tx);
        }
        // a thread in the top, to fix a platform to
        translate([p / 2, p / 2, sc_blk_h - 12]) sc_tear(sc_pilot, 13, 0);
        // threads for the foot bracket
        if (down > 0) for (z = sc_foot_z) translate([p / 2, -1, -down + z]) rotate([-90, 0, 0]) cylinder(d = sc_pilot, h = 8);
    }
}
// as printed: lying on the face the foot bracket screws to
module sc_leg()   { rotate([0, 0, sc_leg_l > scissor_bed - 4 ? 45 : 0]) translate([sc_leg_l - sc_blk_h, 0, 0]) rotate([0, 0, 90]) rotate([90, 0, 0]) sc_post_placed(sc_leg_l - sc_blk_h); }
module sc_block() { sc_post_placed(0); }

// ---- foot bracket ---------------------------------------------------------------
// An angle that screws to the outer face of a leg and to the board.  In the
// post's frame, on its y = 0 face, z = 0 on the board.
sc_foot_t = 5;
sc_foot_z = [20, 30];
sc_foot_out = 30;
module sc_foot_placed() {
    difference() {
        translate([sc_post, 0, 0]) rotate([0, -90, 0]) linear_extrude(sc_post)
            polygon([[0, 0], [0, -sc_foot_out], [sc_foot_t, -sc_foot_out], [sc_foot_t, -sc_foot_t - 8],
                     [sc_foot_t + 8, -sc_foot_t], [sc_foot_z[1] + 6, -sc_foot_t], [sc_foot_z[1] + 6, 0]]);
        for (z = sc_foot_z) translate([sc_post / 2, 1, z]) rotate([90, 0, 0]) sc_tear(sc_free, sc_foot_t + 2, 90);
        translate([sc_post / 2, -sc_foot_out + 9, -1]) sc_tear(4.5, sc_foot_t + 2, 90);
    }
}
module sc_foot() { rotate([0, 90, 0]) sc_foot_placed(); }

// ---- bridge ---------------------------------------------------------------------
// Carries the top frame on the top plate.  Sketch: x along the bridge, y up
// from the top plate's top face.
sc_bb = sc_hole + 12;
module sc_bridge_2d() {
    xe = sc_xc + sc_rt - 0.3;
    module bar(a, b) { hull() { translate(a) circle(d = sc_ch); translate(b) circle(d = sc_ch); } }
    translate([-sc_bb, 0]) square([2 * sc_bb, sc_ch]);
    translate([-xe, sc_Hc - sc_ch]) square([2 * xe, sc_ch]);
    for (m = [0, 1]) mirror([m, 0]) translate([sc_xc - sc_lug - 0.15, sc_Hc - eps]) square([sc_lug, 2 * sc_lug_z + eps]);
    if (sc_Hc > 2.5 * sc_ch) for (m = [0, 1]) mirror([m, 0]) {
        bar([sc_bb - sc_ch / 2, sc_ch / 2], [sc_xc - sc_ch, sc_Hc - sc_ch / 2]);
        bar([sc_bb - sc_ch / 2, sc_ch / 2], [sc_bb - sc_ch / 2, sc_Hc - sc_ch / 2]);
        bar([0, sc_ch / 2], [sc_bb - sc_ch / 2, sc_Hc - sc_ch / 2]);
    } else translate([-sc_bb, 0]) square([2 * sc_bb, sc_Hc]);
}
// as printed, flat
module sc_bridge() {
    difference() {
        linear_extrude(sc_ch) sc_bridge_2d();
        // bolts down through the top plate's mounting holes
        for (x = [-1, 1]) translate([x * sc_hole, -1, sc_ch / 2]) rotate([-90, 0, 0]) sc_tear(top_hole_d, sc_ch + 2, 180);
        // screws through the lugs into the rails
        for (x = [-1, 1]) translate([x * (sc_xc - sc_lug / 2), sc_Hc + sc_lug_z, sc_ch / 2]) rotate([0, 90, 0]) sc_tear(sc_free, sc_lug + 2, 90, center = true);
    }
}

// ---- in place ---------------------------------------------------------------------
// side 0 is +Y, 1 is -Y, 2 is -X, 3 is +X.  Fixed pins are at the -x and -y ends.
module sc_side_at(i) {
    translate([0, sc_y0, 0]) {
        if (i == 0) children();
        else if (i == 1) mirror([0, 1, 0]) children();
        else if (i == 2) rotate(90) children();
        else mirror([1, 0, 0]) rotate(90) children();
    }
}
function sc_side_z(i) = i < 2 ? sc_zx : sc_zy;
module sc_corner_at(sx, sy) {
    translate([sx * sc_xc, sc_y0 + sy * sc_xc, 0]) mirror([sx > 0 ? 1 : 0, 0, 0]) mirror([0, sy > 0 ? 1 : 0, 0]) children();
}
module sc_frame(down = 0) {
    for (i = [0:3]) sc_side_at(i) translate([0, 0, sc_side_z(i)]) sc_rail_placed();
    for (sx = [-1, 1], sy = [-1, 1]) sc_corner_at(sx, sy) translate([0, 0, sc_z0]) sc_post_placed(down);
}
// everything that stands still
module sc_base() {
    sc_frame(sc_leg_l - sc_blk_h);
    for (sx = [-1, 1], sy = [-1, 1]) sc_corner_at(sx, sy) translate([0, 0, plate_z0]) sc_foot_placed();
}
// everything that rides on the top plate
module sc_top(e) {
    translate([0, 0, sc_rise(e)]) sc_frame();
    for (sy = [-1, 1]) translate([0, sy * sc_hole + sc_ch / 2, e + cap_top + top_h + 0.02]) rotate([90, 0, 0]) sc_bridge();
    // spacers under the outer arms at the top rails' fixed pins
    for (i = [0:3]) sc_side_at(i) translate([sc_sf, sc_o1, sc_side_z(i) + sc_rise(e)]) rotate([-90, 0, 0]) sc_spacer();
}
// the arms of one side, in its frame, with z = 0 on its bottom pin line.  which: 0 both layers, 1 or 2 one of them
module sc_stack(e, which = 0, only = -1) {
    a = sc_ang(e);  h = sc_h(e);
    for (k = [0:sc_n - 1]) if (only < 0 || only == k) {
        if (which != 2) sc_arm_at(sc_sf + sc_L / 2 * cos(a), (k + 0.5) * h, a, sc_o1);
        if (which != 1) sc_arm_at(sc_sf + sc_L / 2 * cos(a), (k + 0.5) * h, -a, sc_o2);
    }
}
module sc_stacks(e, which = 0) {
    for (i = [0:3]) sc_side_at(i) translate([0, 0, sc_side_z(i)]) {
        sc_stack(e, which);
        // spacer under the outer arm at the bottom rail's sliding pin
        if (which == 0) translate([sc_sf + sc_L * cos(sc_ang(e)), sc_o1, 0]) rotate([-90, 0, 0]) sc_spacer();
    }
}
module scissors(e) {
    color("#566573") sc_base();
    color("#7d5ba6") sc_top(e);
    color("#e08e45") sc_stacks(e);
}

// ---- print plates ---------------------------------------------------------------
module sc_arms_plate() {
    nx = max(1, floor((max(bed_x, scissor_bed) + 3) / (sc_L + sc_b + 3)));
    ny = max(1, floor((max(bed_y, scissor_bed) + 3) / (sc_b + 3)));
    count = min(sc_arms, nx * ny);
    echo(str("this plate holds ", count, " of the ", sc_arms, " scissor arms (bed fits ", nx * ny, ")"));
    for (i = [0:count - 1]) translate([(i % nx) * (sc_L + sc_b + 3), floor(i / nx) * (sc_b + 3), 0]) sc_arm();
}
module sc_spacers_plate() { for (i = [0:7]) translate([(i % 4) * 12, floor(i / 4) * 12, 0]) sc_spacer(); }
