// ---------------------------------------------------------------------------
//  Housing: two side plates with grooves that steer the pin ends, a cover over
//  the gears (it carries the motor, or the worm gearbox), and a rail for the
//  stored chain.
//
//  All plates are modelled lying on the print bed, outer face down:
//    model x = global X,  model y = global Z (up),  model z = thickness.
// ---------------------------------------------------------------------------

Yi = W / 2 + side_clear;          // inner face of a side plate, measured from the chain mid plane
Yo = Yi + plateT;                // outer face

motor_ang = 110;                  // where the pinion sits round sync gear A
motor_pos = CA + gear_m * (gear_T + pinion_teeth) / 2 * [cos(motor_ang), sin(motor_ang)];
gear_ro   = gear_m * (gear_T + 2) / 2;
// the worm gearbox hangs below the gears, so its cover reaches down to the base
cover_z0  = worm_drive ? max(plate_z0, min(-gear_ro - 9 * k, gb_low - 2)) : -gear_ro - 9 * k;
cover_z1  = worm_drive ? plate_z1 : max(plate_z1, motor_pos[1] + nema / 2 + 4);

blk_x0 = w / 2 + r_e + 0.5;       // column guide blocks start here
blk_w  = 11 * k;
blk_z0 = R_tip + 3 * k;

// through bolts [X, Z, also_in_cover]
bolts = [
    [ blk_x0 + blk_w / 2, guide_h - 7 * k, true], [-(blk_x0 + blk_w / 2), guide_h - 7 * k, true],
    [ plate_x - 7 * k, plate_z1 - 7 * k, true],   [-(plate_x - 7 * k), plate_z1 - 7 * k, true],
    [ plate_x - 7 * k, -Rp + r_e + 10 * k, true], [-(plate_x - 7 * k), -Rp + r_e + 10 * k, true],
    [ plate_x - 8 * k, plate_z0 + base_t / 2, false], [-(plate_x - 8 * k), plate_z0 + base_t / 2, false],
    // two rather than one in the middle, so that a plate cut down its centre line has one in each half
    [ blk_x0 + blk_w / 2, plate_z0 + base_t / 2, false], [-(blk_x0 + blk_w / 2), plate_z0 + base_t / 2, false]
];

module rounded_rect_2d(x0, y0, x1, y1, r = 4 * k) {
    offset(r = r) offset(delta = -r) translate([x0, y0]) square([x1 - x0, y1 - y0]);
}
module plate_outline_2d() {
    difference() {
        rounded_rect_2d(-plate_x, plate_z0, plate_x, plate_z1);
        if (coil) dovetail_notches_2d();     // the magazines key into both ends
    }
}
module cover_outline_2d() { rounded_rect_2d(-plate_x, cover_z0, plate_x, cover_z1); }

// track for the pin ends of chain A
module groove_A_2d() {
    gw = groove_w;
    translate([-plate_x - 1, -Rp - gw / 2]) square([plate_x + 1 + CA[0], gw]);
    translate(CA) ring_sector(Rp - gw / 2, Rp + gw / 2, -91, 1);
    translate([-w / 2 - gw / 2, 0]) square([gw, plate_z1 + 1]);
    if (coil) groove_mouth_2d(1);
}
module grooves_2d() { groove_A_2d(); mirror([1, 0]) groove_A_2d(); }

// solid blocks that space the two side plates apart
module spacers_2d() {
    intersection() {
        plate_outline_2d();
        union() {
            for (m = [0, 1]) mirror([m, 0]) {
                translate([blk_x0, blk_z0]) square([blk_w, guide_h - blk_z0 + 1]);        // column guide
                translate([plate_x - 14 * k, plate_z1 - 14 * k]) square([15 * k, 15 * k]);    // top corner
                translate([plate_x - 14 * k, -Rp + r_e + 3 * k]) square([15 * k, 14 * k]);    // above the tail
            }
            translate([-plate_x - 1, plate_z0 - 1]) square([2 * plate_x + 2, base_t + 1]); // floor
        }
    }
}

module bolt_holes(h, cover_only = false) {
    for (b = bolts) if (!cover_only || b[2])
        translate([b[0], b[1], -1]) cylinder(d = bolt_d + 0.4, h = h + 2);
}

// A hole along the plate's own y (up, in the machine) through something that
// is printed lying flat: a teardrop, so that it needs no support.
module hole_up(d, h) { rotate([-90, 0, 0]) linear_extrude(h) teardrop_2d(d, 180); }

// Drive-side plate: grooves, the spacer blocks, and a boss at each shaft that
// the sprocket's disc runs against.  The shafts pass through without touching:
// they turn on their axles, not in this plate.
module plate_drive() {
    difference() {
        union() {
            linear_extrude(plateT) plate_outline_2d();
            translate([0, 0, plateT - eps]) linear_extrude(cavity + eps) spacers_2d();
            for (sx = [-1, 1]) translate([sx * CA[0], 0, plateT - eps]) cylinder(r = hub_r, h = sp_boss_h + eps);
            // a pillar round the catch's axle, which also spaces the plates apart
            if (catch_on) translate([c_x, c_z, plateT - eps]) cylinder(r = c_pil_r, h = cavity + eps);
        }
        if (catch_on) translate([c_x, c_z, -1]) cylinder(d = axle_hole, h = plateT + cavity + 2);
        translate([0, 0, plateT - groove_d]) linear_extrude(groove_d + eps) grooves_2d();
        for (sx = [-1, 1]) translate([sx * CA[0], 0, 0]) {
            translate([0, 0, -1]) cylinder(d = shaft_d + 1.2, h = plateT + sp_boss_h + 2);
            // room for the taper under each gear's boss
            translate([0, 0, -eps]) cylinder(r1 = gear_hub_r + 0.7, r2 = shaft_d / 2 + 0.6, h = gear_hub_r - shaft_d / 2 + 0.1);
        }
        if (!worm_drive) translate([motor_pos[0], motor_pos[1], -1]) cylinder(d = motor_shaft_d + 3, h = plateT + 2);
        bolt_holes(plateT + cavity);
        // screw-down holes through the floor, for fixing the unit to a board
        for (sx = [-1, 1]) translate([sx * plate_x / 2, plate_z0 - 1, plateT + cavity / 2]) hole_up(4.5, base_t + 2);
    }
}

// The end of an axle in a plate: a ring that stands against the bearing's
// inner ring, and the axle's hole.
module axle_ring(h = ring_h) { translate([0, 0, plateT - eps]) cylinder(d = tube_od, h = h + eps); }
module axle_bore(h = ring_h) { translate([0, 0, -1]) cylinder(d = axle_hole, h = plateT + h + 2); }

// Plain plate: grooves and the two axles.  (Symmetric, so no left/right to worry about.)
module plate_plain() {
    difference() {
        union() {
            linear_extrude(plateT) plate_outline_2d();
            for (sx = [-1, 1]) translate([sx * CA[0], 0, 0]) axle_ring();
        }
        translate([0, 0, plateT - groove_d]) linear_extrude(groove_d + eps) grooves_2d();
        for (sx = [-1, 1]) translate([sx * CA[0], 0, 0]) axle_bore();
        // the catch's axle.  This plate is seen from its other face, so X is reversed.
        if (catch_on) translate([-c_x, c_z, -1]) cylinder(d = axle_hole, h = plateT + 2);
        bolt_holes(plateT);
    }
}

// Cover: stands off the drive-side plate on bosses, carries the motor on its
// outside, and holds the outer end of each axle.
module motor_holes() {
    shaft = motor_shaft_d + 2.5;
    deep  = motor_boss + 0.1;
    translate([0, 0, -1]) cylinder(d = shaft, h = plateT + 2);                 // shaft
    translate([0, 0, -eps]) cylinder(d = pilot_d, h = deep);                    // pilot boss recess (outside)
    // The recess is on the bed face, so its ceiling closes in at 45 degrees
    // rather than lying flat across it.  The opening this leaves on the gear
    // side is smaller than the pinion, which still runs against the cover.
    top = max(shaft, pilot_d - 2 * (plateT - deep));
    translate([0, 0, deep - 2 * eps]) cylinder(d1 = pilot_d, d2 = top, h = (pilot_d - top) / 2 + 4 * eps);
    // screw heads sink in flush: M3 into the motor, or M5 through its flange to a nut
    head_d = motor_m3 ? 6.4 : 9.6;
    head_h = min(motor_m3 ? 3.2 : 5.2, plateT - 2);
    for (sx = [-1, 1], sy = [-1, 1]) translate([sx * nema_screw, sy * nema_screw, 0]) {
        translate([0, 0, -1]) cylinder(d = nema_hole, h = plateT + 2);
        translate([0, 0, plateT - head_h]) cylinder(d = head_d, h = head_h + 1);
    }
}
module plate_cover() {
    difference() {
        union() {
            linear_extrude(plateT) cover_outline_2d();
            for (b = bolts) if (b[2]) translate([b[0], b[1], plateT - eps]) cylinder(d = bolt_d + 7 * k, h = cover_off + eps);
            // each gear's bearing stands against a ring; at A, with a worm drive, the wheel's neck comes through instead
            for (sx = [-1, 1]) if (!(worm_drive && sx > 0)) translate([sx * CA[0], 0, 0]) axle_ring(gear_gap);
        }
        bolt_holes(plateT + cover_off, cover_only = true);
        for (sx = [-1, 1]) if (!(worm_drive && sx > 0)) translate([sx * CA[0], 0, 0]) axle_bore(gear_gap);
        if (worm_drive) {
            translate([CA[0], 0, -1]) cylinder(r = dog_ro + 0.6, h = plateT + 2);
            // screws into the gearbox case, heads sunk on the gear side
            for (p = gb_post) translate([p[0], p[1], 0]) {
                translate([0, 0, -1]) cylinder(d = 3.4, h = plateT + 2);
                translate([0, 0, plateT - 3.2]) cylinder(d = 6.4, h = 4);
            }
        } else translate([motor_pos[0], motor_pos[1], 0]) motor_holes();
        if (catch_on) {
            // the catch's pinion goes in through the cover, and two screws from outside
            // cut their own thread in these holes to hold its cup
            // (where that hole would leave only a sliver at the cover's edge, it is a notch instead)
            hull() for (x = c_x + c_hole_r > plate_x - 2 * ks ? [c_x, plate_x + c_hole_r] : [c_x])
                translate([x, c_z, -1]) cylinder(r = c_hole_r, h = plateT + 2);
            for (p = c_ears) translate([p[0], p[1], -1]) cylinder(d = 2.7, h = plateT + 2);
        }
    }
}

// One length of track for the stored chain.  Printed as drawn: a U channel,
// floor down.  The groove roof is sloped so it prints without support.
// Stands on the same board as the housing and butts against its side.
rail_top = -Rp + groove_w / 2 + 5 * k;
module rail() {
    h   = rail_top - plate_z0;                 // wall height
    gz  = -Rp - plate_z0;                      // groove centre height above the board
    gw  = groove_w;
    difference() {
        translate([0, -Yo, 0]) cube([rail_len, 2 * Yo, h]);
        // chain channel
        translate([-1, -Yi, base_t]) cube([rail_len + 2, 2 * Yi, h]);
        // pin grooves with a 45 degree roof
        for (sy = [-1, 1]) translate([-1, sy * Yi, gz]) rotate([90, 0, 90])
            linear_extrude(rail_len + 2) polygon([
                [-sy * eps, -gw / 2], [sy * groove_d, -gw / 2], [sy * groove_d, gw / 2], [-sy * eps, gw / 2 + groove_d]]);
        // screw-down holes
        for (x = [rail_len * 0.2, rail_len * 0.8]) translate([x, 0, -1]) cylinder(d = 4.5, h = base_t + 2);
    }
}

// ---- placement in the assembly ---------------------------------------------
module place_drive_plate() { translate([0, Yo, 0]) rotate([90, 0, 0]) children(); }
module place_plain_plate() { translate([0, -Yo, 0]) rotate([0, 0, 180]) rotate([90, 0, 0]) children(); }
module place_cover()       { translate([0, Yo + cover_off + plateT, 0]) rotate([90, 0, 0]) children(); }
module place_on_shaft(sx)  { translate([sx * CA[0], 0, 0]) rotate([90, 0, 0]) children(); }

// the motor's body, for the picture
module motor_dummy(shaft = true) {
    color("#444") translate([-nema / 2, -nema / 2, 0]) cube([nema, nema, motor_len]);
    if (motor_brake > 0) color("#666") translate([0, 0, motor_len]) cylinder(d = nema - 2, h = motor_brake);
    if (shaft) color("#bbb") translate([0, 0, -motor_shaft_len]) cylinder(d = motor_shaft_d, h = motor_shaft_len);
}
