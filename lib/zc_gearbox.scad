// ---------------------------------------------------------------------------
//  Worm gearbox.
//
//  The case is an open tray that screws against the outside of the cover.  The
//  motor bolts to one end wall and lies flat along the housing, the worm runs
//  the length of the tray under the wheel, and the wheel turns on axle A, which
//  carries on through the cover into the tray's floor.  Three dogs on the
//  wheel's neck reach through the cover into sync gear A.
//
//  Under load the wheel pushes the worm away from the motor.  The worm's far
//  end is carried by a 608 bearing in the far wall, on a short 8 mm pin, and
//  pushes on the bearing's inner ring through a printed washer, so the motor's
//  own bearings carry no thrust.
//
//  Case model, like the plates:  x = global X,  y = global Z (up),
//  z = 0 on the outer face (the bed), rising towards the cover.
// ---------------------------------------------------------------------------

Yc       = Yo + cover_off + plateT;       // outer face of the cover
gb_t     = 3 * ks;                        // floor of the case
gb_h     = gb_t + gb_in;
Yw       = Yc + gb_in - nema / 2;         // plane of the worm's axis: the motor's side lies against the case's floor
gb_front = Yc + gb_h;                     // outer face of the case
gb_zw    = gb_t + nema / 2;               // the worm's axis above the case's outer face
gb_half  = wheel_od / 2 + 1.5 * k;        // half length of the chamber
gb_xm    = CA[0] + gb_half;               // inner face of the motor wall
gb_xf    = CA[0] - gb_half;               // inner face of the far wall
motor_face_x = gb_xm + gb_wall;
// four screws from the cover into the case [X, Z]
gb_post  = [for (sx = [-1, 1], sz = [-1, 1])
            [CA[0] + sx * (gb_half + gb_wall + 0.5), -worm_a + sz * gb_post_z]];
// the far wall is thickened round the worm's bearing
gb_seat_t = sb_w + 2.5;                   // wall needed there
gb_seat_w = max(sb_od + 8, motor_m3 ? 2 * nema_screw + 8 : 0);   // wide enough to take in the hex key holes beside it

// The worm, along its own axis from the far end.  It is modelled as printed:
// standing on the flat end that takes the thrust, bore upwards.  It lies
// wholly inside the chamber, so it drops in from the open side; the motor's
// shaft comes in through one wall and the pin through the other.
washer_t  = 1.0;                          // printed washer between the worm and its bearing
worm_x0   = gb_xm - 0.5;                  // global X of the worm's motor end, with a little end float
worm_xt   = gb_xf + washer_t;             // and of its far end
worm_len  = worm_x0 - worm_xt;
worm_z0   = 1;                            // the thread starts just clear of the end
worm_tl   = worm_len - worm_z0;           // thread
worm_bore = motor_shaft_len - gb_wall;    // how far the motor's shaft reaches in
worm_pin  = 12;                           // depth of the hole for the pin
worm_pin_len = worm_pin + washer_t + sb_w;      // ends flush with the bearing's outer face

module worm() {
    difference() {
        union() {
            cylinder(d = worm_root, h = worm_z0 + eps);
            // the thread grows out of the root at 45 degrees, so its first turn needs no support
            intersection() {
                translate([0, 0, worm_z0])
                    linear_extrude(height = worm_tl, twist = -360 * worm_tl / wp, slices = ceil(worm_tl / wp * worm_fn / 3), convexity = 10)
                        worm_2d();
                translate([0, 0, worm_z0]) cylinder(r1 = worm_root / 2, r2 = worm_root / 2 + worm_tl, h = worm_tl);
            }
        }
        translate([0, 0, worm_len - worm_bore - 1]) linear_extrude(worm_bore + 2) motor_bore_2d();
        // the pin: gripped, like a chain pin in its knuckle.  The hole's end is a cone, to print without support.
        translate([0, 0, -1]) cylinder(d = sb_id + pin_grip, h = worm_pin + 1);
        translate([0, 0, worm_pin - eps]) cylinder(d1 = sb_id + pin_grip, d2 = 0.5, h = sb_id / 2);
        // a small chamfer keeps the first layer's squash off the washer
        difference() {
            translate([0, 0, -eps]) cylinder(d = worm_root + 2, h = 0.5);
            translate([0, 0, -2 * eps]) cylinder(d1 = worm_root - 1, d2 = worm_root + 0.2, h = 0.6);
        }
    }
}

// Worm wheel, printed outer face down:
//   wheel (bearing in its face) -> hub -> neck through the cover -> dogs into sync gear A
wheel_hub_r = max(dog_ro, sb_pocket / 2 + 3.5);
wheel_hub_l = Yw - wheel_w / 2 - Yc - 0.3;
wheel_z1    = wheel_w + wheel_hub_l;                    // the hub stops just short of the cover
wheel_zg    = wheel_z1 + 0.3 + plateT + gear_gap;       // the face of sync gear A, where its bearing is
module worm_wheel() {
    difference() {
        union() {
            // each tooth has one flank for each side of the worm's thread
            linear_extrude(height = wheel_w, twist = -wheel_tw, slices = 8, convexity = 6)
                gear_2d(worm_teeth, wm, w_pa_bed, 0.2, w_ha, w_hf, w_pa);
            cylinder(r = wheel_hub_r, h = wheel_z1);
            cylinder(r = dog_ro, h = wheel_zg - 0.6);    // the neck stops short of the gear's bearing
            linear_extrude(wheel_zg + dog_len) dogs_2d();
        }
        pocket_down();
        translate([0, 0, -1]) cylinder(d = bore_d, h = wheel_zg + dog_len + 2);
    }
}

// Printed spacers, standing on the bed: a tube between the bearings on each
// axle (one more, with a worm drive, from sync gear A out to the wheel), and
// the washer under the worm.
tube_main  = Yo + Yi + gear_gap + gearW - ring_h - 2 * sb_w;      // sprocket bearing to gear bearing
tube_wheel = Yw + wheel_w / 2 - sb_w - (Yo + gear_gap + gearW);   // gear A's bearing to the wheel's
module tube(l) { difference() { cylinder(d = tube_od, h = l); translate([0, 0, -1]) cylinder(d = tube_id, h = l + 2); } }
spacer_gb  = concat([tube_main, tube_main], worm_drive ? [tube_wheel, washer_t] : []);     // zc_catch.scad adds its own to make spacer_lens
module spacers_plate() {
    for (i = [0:len(spacer_lens) - 1]) translate([i * (tube_od + 5), 0, 0]) tube(spacer_lens[i]);
}

module gb_inside_2d() {
    hull() {
        translate([gb_xf, -worm_a - gb_in / 2]) square([2 * gb_half, gb_in]);
        translate(CA) circle(r = gb_half);
    }
}
module gb_outline_2d() {
    offset(r = gb_wall) gb_inside_2d();
    for (p = gb_post) translate(p) circle(d = gb_post_d);
}

module gearbox() {
    zf = gb_zw - wheel_w / 2;             // the wheel's outer face
    difference() {
        union() {
            linear_extrude(gb_t) gb_outline_2d();
            linear_extrude(gb_h) difference() { gb_outline_2d(); gb_inside_2d(); }
            // pedestal under the wheel, with a ring that stands against its bearing
            translate([CA[0], 0, 0]) {
                cylinder(d = sb_od + 4, h = zf - ring_h);
                cylinder(d = tube_od, h = zf);
            }
            // the far wall, thickened round the worm's bearing: a pillar from the bed up, so nothing overhangs
            if (gb_seat_t > gb_wall) translate([gb_xf - gb_seat_t, -worm_a - gb_seat_w / 2, 0]) {
                cube([gb_seat_t, gb_seat_w, gb_zw]);
                translate([0, gb_seat_w / 2, gb_zw]) rotate([0, 90, 0]) cylinder(d = gb_seat_w, h = gb_seat_t);
            }
        }
        // axle A
        translate([CA[0], 0, -1]) cylinder(d = axle_hole, h = zf + 2);
        // Holes through the end walls lie on their sides on the bed, so they are teardrops.
        // motor wall: the shaft, a recess for the pilot boss, and four screws
        translate([gb_xm - 1, -worm_a, gb_zw]) rotate([0, 90, 0]) linear_extrude(gb_wall + 2) {
            teardrop_2d(motor_shaft_d + 3, 90);
            for (a = [-1, 1], b = [-1, 1]) translate([a * nema_screw, b * nema_screw]) teardrop_2d(nema_hole, 90);
        }
        translate([motor_face_x - motor_boss, -worm_a, gb_zw]) rotate([0, 90, 0]) linear_extrude(motor_boss + 1) teardrop_2d(pilot_d, 90);
        // far wall: the bearing's pocket, open to the chamber, and a hole behind it for the pin
        translate([gb_xf - sb_w, -worm_a, gb_zw]) rotate([0, 90, 0]) linear_extrude(sb_w + 1) teardrop_2d(sb_pocket, 90);
        translate([gb_xf - max(gb_wall, gb_seat_t) - 1, -worm_a, gb_zw]) rotate([0, 90, 0]) linear_extrude(max(gb_wall, gb_seat_t) + 2) teardrop_2d(sb_seat, 90);
        // and holes to reach a NEMA 17's screws with a hex key
        if (motor_m3) translate([gb_xf - max(gb_wall, gb_seat_t) - 1, -worm_a, gb_zw]) rotate([0, 90, 0]) linear_extrude(max(gb_wall, gb_seat_t) + 2)
            for (a = [-1, 1], b = [-1, 1]) translate([a * nema_screw, b * nema_screw]) teardrop_2d(5, 90);
        // pilot holes for the screws that come through the cover
        for (p = gb_post) translate([p[0], p[1], gb_h - 11]) cylinder(d = 2.7, h = 12);
    }
}

// ---- placement ---------------------------------------------------------------
module place_gearbox()   { translate([0, gb_front, 0]) rotate([90, 0, 0]) children(); }
// rot turns the worm about its axis, seen from the motor end as before
module worm_placed(rot)  { translate([worm_xt, Yw, -worm_a]) rotate([0, 90, 0]) rotate(-rot) worm(); }
module wheel_placed(rot) { translate([CA[0], Yw + wheel_w / 2, 0]) rotate([90, 0, 0]) rotate(rot) worm_wheel(); }
module motor_placed(shaft = true) {
    if (worm_drive) translate([motor_face_x, Yw, -worm_a]) rotate([0, 90, 0]) motor_dummy(shaft);
    else translate([motor_pos[0], Yc, motor_pos[1]]) rotate([-90, 0, 0]) motor_dummy(shaft);
}

// ---- bearings, axles and spacers, for the picture and the fit check ------------
module ring_part(id, od, l) { difference() { cylinder(d = od, h = l); translate([0, 0, -1]) cylinder(d = id, h = l + 2); } }
// something drawn along +z, put on a line parallel to Y at [x, z], starting at y
module along_y(x, y, z = 0) { translate([x, y, z]) rotate([-90, 0, 0]) children(); }
axle_stick = 9;                                     // thread left for a washer and a nut
function axle_y1(sx) = (worm_drive && sx > 0) ? gb_front : Yc;     // where each axle ends
function axle_len(sx) = ceil((Yo + axle_y1(sx) + 2 * axle_stick) / 5) * 5;
module hardware() {
    yb1 = -Yi + ring_h;                             // sprocket bearing
    yb2 = Yo + gear_gap + gearW - sb_w;             // gear bearing
    for (sx = [-1, 1]) {
        x = sx * CA[0];
        color("#b8bcc4") along_y(x, -Yo - axle_stick) cylinder(d = axle_d, h = Yo + axle_y1(sx) + 2 * axle_stick);
        color("#70757d") { along_y(x, yb1) ring_part(sb_id, sb_od, sb_w); along_y(x, yb2) ring_part(sb_id, sb_od, sb_w); }
        color("#e6e2d8") along_y(x, yb1 + sb_w) tube(tube_main);
    }
    if (worm_drive) {
        yb3 = Yw + wheel_w / 2 - sb_w;              // wheel bearing
        color("#70757d") along_y(CA[0], yb3) ring_part(sb_id, sb_od, sb_w);
        color("#e6e2d8") along_y(CA[0], yb2 + sb_w) tube(tube_wheel);
        // the worm's bearing, washer and pin
        translate([gb_xf - sb_w, Yw, -worm_a]) rotate([0, 90, 0]) {
            color("#70757d") ring_part(sb_id, sb_od, sb_w);
            color("#e6e2d8") translate([0, 0, sb_w]) tube(washer_t);
            color("#b8bcc4") translate([0, 0, sb_w + washer_t + worm_pin - worm_pin_len]) cylinder(d = sb_id, h = worm_pin_len);
        }
    }
    if (catch_on) catch_hardware();
}
