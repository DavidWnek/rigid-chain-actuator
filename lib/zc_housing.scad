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
    [0, plate_z0 + base_t / 2, false]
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

// Drive-side plate: grooves, the spacer blocks, big shaft bores, and a boss
// round each bore that the sprocket's disc runs against.
module plate_drive() {
    difference() {
        union() {
            linear_extrude(plateT) plate_outline_2d();
            translate([0, 0, plateT - eps]) linear_extrude(cavity + eps) spacers_2d();
            for (sx = [-1, 1]) translate([sx * CA[0], 0, plateT - eps]) cylinder(r = hub_r, h = sp_boss_h + eps);
        }
        translate([0, 0, plateT - groove_d]) linear_extrude(groove_d + eps) grooves_2d();
        for (sx = [-1, 1]) translate([sx * CA[0], 0, -1]) cylinder(d = shaft_d + 0.35, h = plateT + sp_boss_h + 2);
        if (!worm_drive) translate([motor_pos[0], motor_pos[1], -1]) cylinder(d = motor_shaft_d + 3, h = plateT + 2);
        bolt_holes(plateT + cavity);
        // screw-down holes through the floor, for fixing the unit to a board
        for (sx = [-1, 1]) translate([sx * plate_x / 2, plate_z0 - 1, plateT + cavity / 2]) hole_up(4.5, base_t + 2);
    }
}

// Plain plate: grooves and small shaft bores.  (Symmetric, so no left/right to worry about.)
module plate_plain() {
    difference() {
        linear_extrude(plateT) plate_outline_2d();
        translate([0, 0, plateT - groove_d]) linear_extrude(groove_d + eps) grooves_2d();
        for (sx = [-1, 1]) translate([sx * CA[0], 0, -1]) cylinder(d = shaft_end + 0.35, h = plateT + 2);
        bolt_holes(plateT);
    }
}

// Cover: stands off the drive-side plate on bosses, carries the motor on its
// outside, and has a stub for the outer end of each gear.
module nema17_holes() {
    shaft = motor_shaft_d + 2.5;
    translate([0, 0, -1]) cylinder(d = shaft, h = plateT + 2);                 // shaft
    translate([0, 0, -eps]) cylinder(d = 22.5, h = 2.6);                        // pilot boss recess (outside)
    // The recess is on the bed face, so its ceiling closes in at 45 degrees
    // rather than lying flat across it.  The opening this leaves on the gear
    // side is smaller than the pinion, which still runs against the cover.
    top = max(shaft, 22.5 - 2 * (plateT - 2.6));
    translate([0, 0, 2.6 - 2 * eps]) cylinder(d1 = 22.5, d2 = top, h = (22.5 - top) / 2 + 4 * eps);
    for (sx = [-1, 1], sy = [-1, 1]) translate([sx * 15.5, sy * 15.5, 0]) {
        translate([0, 0, -1]) cylinder(d = 3.4, h = plateT + 2);
        translate([0, 0, plateT - 3.2]) cylinder(d = 6.4, h = 4);              // screw heads sink in flush
    }
}
module plate_cover() {
    difference() {
        union() {
            linear_extrude(plateT) cover_outline_2d();
            for (b = bolts) if (b[2]) translate([b[0], b[1], plateT - eps]) cylinder(d = bolt_d + 7 * k, h = cover_off + eps);
            for (sx = [-1, 1]) translate([sx * CA[0], 0, plateT - eps]) {
                cylinder(d = shaft_d + 5 * k, h = gear_gap - 0.3);
                if (!(worm_drive && sx > 0)) cylinder(d = shaft_end, h = gearW - 2.5 * k);
            }
        }
        bolt_holes(plateT + cover_off, cover_only = true);
        if (worm_drive) {
            // the worm wheel's shaft comes through to sync gear A
            translate([CA[0], 0, -1]) cylinder(d = shaft_d + 0.35, h = plateT + gear_gap + 2);
            // screws into the gearbox case, heads sunk on the gear side
            for (p = gb_post) translate([p[0], p[1], 0]) {
                translate([0, 0, -1]) cylinder(d = 3.4, h = plateT + 2);
                translate([0, 0, plateT - 3.2]) cylinder(d = 6.4, h = 4);
            }
        } else translate([motor_pos[0], motor_pos[1], 0]) nema17_holes();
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

// a NEMA 17 body for the picture
module nema17_dummy(shaft = true) {
    color("#444") translate([-21.15, -21.15, 0]) cube([42.3, 42.3, 40]);
    if (shaft) color("#bbb") translate([0, 0, -24]) cylinder(d = motor_shaft_d, h = 24);
}
