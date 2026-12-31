// ---------------------------------------------------------------------------
//  Worm gearbox.
//
//  The case is an open tray that screws against the outside of the cover.  The
//  motor bolts to one end wall and lies flat along the housing, the worm runs
//  the length of the tray under the wheel, and the wheel's shaft passes through
//  the cover into sync gear A.  Under load the wheel pushes the worm away from
//  the motor.  Its far end stands in a blind pocket in the far wall and pushes
//  on the bottom of it, so the motor's own bearings carry no thrust.
//
//  A thumb knob outside the far wall turns the worm by hand.  Its hexagonal
//  shaft passes through a hole in the bottom of the pocket into a socket in
//  the end of the worm.  The worm still pushes on the ring of pocket left
//  round that hole, so the knob carries no thrust.
//
//  Case model, like the plates:  x = global X,  y = global Z (up),
//  z = 0 on the outer face (the bed), rising towards the cover.
// ---------------------------------------------------------------------------

nema        = 42.3;                       // NEMA 17 body, square
nema_screw  = 15.5;                       // its M3 screws, from the shaft
motor_len   = 40;                         // body length (picture and enclosure only)
motor_boss  = 2.5;                        // the pilot boss on the motor's face, plus a little air
motor_shaft_len = 24;

Yc       = Yo + cover_off + plate_t;      // outer face of the cover
gb_wall  = 4;
gb_t     = 3;                             // floor of the case
gb_in    = nema + 0.5;                    // depth inside
gb_h     = gb_t + gb_in;
Yw       = Yc + 0.5 + nema / 2;           // plane of the worm's axis
gb_front = Yc + gb_h;                     // outer face of the case
gb_zw    = gb_t + nema / 2;               // the worm's axis above the case's outer face
gb_half  = wheel_od / 2 + 1.5;            // half length of the chamber
gb_xm    = CA[0] + gb_half;               // inner face of the motor wall
gb_xf    = CA[0] - gb_half;               // inner face of the far wall
motor_face_x = gb_xm + gb_wall;
gb_post_d = 8.5;
// four screws from the cover into the case [X, Z]
gb_post  = [for (sx = [-1, 1], sz = [-1, 1])
            [CA[0] + sx * (gb_half + gb_wall + 0.5), -worm_a + sz * (nema / 2 + 5.5)]];
gb_low   = -worm_a - nema / 2 - 5.5 - gb_post_d / 2;     // lowest point of the case

// The worm, along its own axis from the far end.  It is modelled as printed:
// standing on the flat end that takes the thrust, bore upwards.
worm_j    = worm_root;                    // journal in the far wall: the root of the thread carried on
knob_on   = worm_drive && worm_knob;
worm_seat = gb_wall - (knob_on ? 2 : 1.5);  // depth of the pocket it stands in
knob_af   = min(6, worm_root - 4);        // the knob's hexagonal shaft, across flats
knob_d    = 26;
knob_h    = 8;
mkey_d     = min(motor_key_hole, 2 * (nema / 2 - nema_screw) - 0.3);   // access holes for the motor screws, kept off the floor
// shoulder of the stub under the wheel: narrowed if it would stand in the way of the driver
gb_stub_d = max(shaft_end + 4, min(shaft_d + 5, 2 * (worm_a - nema_screw - mkey_d / 2 - 0.5)));
knob_gap  = 0.6;                          // between the knob and the wall
worm_zs   = gb_wall - motor_boss + 1;     // neck, through the motor wall
worm_x0   = motor_face_x - motor_boss - 0.3;    // global X of the worm's motor end, with a little end float
worm_xt   = gb_xf - worm_seat;            // and of its far end, hard against the bottom of the pocket
worm_len  = worm_x0 - worm_xt;
worm_z0   = worm_seat + 0.5;              // the thread starts just clear of the far wall
worm_tl   = worm_len - worm_zs - worm_z0; // thread
worm_bore = motor_shaft_len - motor_boss + 1;   // depth of the hole for the motor shaft
knob_sock = max(4, min(10, worm_len - worm_bore - 2));   // depth of the knob's socket in the worm, short of the motor's hole
knob_shaft = knob_gap + gb_wall - worm_seat + knob_sock - 0.6;

module worm() {
    difference() {
        union() {
            cylinder(d = worm_j, h = worm_z0 + eps);
            // the thread grows out of the journal at 45 degrees, so its first turn needs no support
            intersection() {
                translate([0, 0, worm_z0])
                    linear_extrude(height = worm_tl, twist = -360 * worm_tl / wp, slices = ceil(worm_tl / wp * 40), convexity = 10)
                        worm_2d();
                translate([0, 0, worm_z0]) cylinder(r1 = worm_j / 2, r2 = worm_j / 2 + worm_tl, h = worm_tl);
            }
            translate([0, 0, worm_len - worm_zs - eps]) cylinder(d = worm_root, h = worm_zs + eps);
        }
        translate([0, 0, worm_len - worm_bore]) linear_extrude(worm_bore + 1) motor_bore_2d();
        if (knob_on) translate([0, 0, -1]) linear_extrude(knob_sock + 1) hex_2d(knob_af + 0.25);
        // a small chamfer keeps the first layer's squash out of the pocket
        difference() {
            translate([0, 0, -eps]) cylinder(d = worm_j + 2, h = 0.5);
            translate([0, 0, -2 * eps]) cylinder(d1 = worm_j - 1, d2 = worm_j + 0.2, h = 0.6);
        }
    }
}

// Thumb knob, printed face down with its shaft upwards.  The shaft pushes
// into the worm; a drop of glue makes it permanent.
module knob() {
    n = 10;
    difference() {
        union() {
            hull() {
                translate([0, 0, 1]) cylinder(d = knob_d, h = knob_h - 2, $fn = 72);
                cylinder(d = knob_d - 2, h = knob_h, $fn = 72);
            }
            linear_extrude(knob_h + knob_shaft - 0.6) hex_2d(knob_af);
            translate([0, 0, knob_h + knob_shaft - 0.6 - eps]) linear_extrude(0.6, scale = (knob_af - 1) / knob_af) hex_2d(knob_af);
        }
        // finger scallops round the rim
        for (i = [0:n - 1]) rotate(i * 360 / n) translate([knob_d / 2 + 1.6, 0, -1]) cylinder(d = 6, h = knob_h + 2, $fn = 32);
        // a dimple to show it turning
        translate([knob_d / 2 - 6.5, 0, -0.01]) cylinder(d1 = 3.4, d2 = 2.2, h = 0.6, $fn = 24);
    }
}

// Worm wheel, printed outer face down:
//   wheel -> hub -> journal through the cover -> spline into sync gear A
wheel_hub_l = Yw - wheel_w / 2 - Yc - 0.3;
wheel_jl    = plate_t + gear_gap;
module worm_wheel() {
    z1 = wheel_w + wheel_hub_l;
    z2 = z1 + 0.3 + wheel_jl;
    difference() {
        union() {
            // each tooth has one flank for each side of the worm's thread
            linear_extrude(height = wheel_w, twist = -wheel_tw, slices = 8, convexity = 6)
                gear_2d(worm_teeth, wm, w_pa_bed, 0.2, w_ha, w_hf, w_pa);
            cylinder(d = shaft_d + 5, h = z1);
            cylinder(d = shaft_d, h = z2);
            // drive spline, with a lead-in on its last 1.3 mm
            linear_extrude(z2 + gear_w - 3) spline_2d();
            translate([0, 0, z2 + gear_w - 3]) intersection() {
                linear_extrude(1.3) spline_2d();
                cylinder(d1 = shaft_d, d2 = shaft_d - 2.6, h = 1.3);
            }
        }
        // socket for the stub in the case
        translate([0, 0, -1]) cylinder(d = shaft_end + 0.4, h = 6);
    }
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
            // stub that carries the outer end of the wheel
            translate([CA[0], 0, 0]) {
                cylinder(d = gb_stub_d, h = zf - 0.3);
                cylinder(d = shaft_end, h = zf + 4.5);
            }
        }
        // Holes through the end walls lie on their sides on the bed, so they are teardrops.
        // motor wall: pilot (the worm goes in through it) and four screws
        translate([gb_xm - 1, -worm_a, gb_zw]) rotate([0, 90, 0]) linear_extrude(gb_wall + 2) {
            teardrop_2d(22.5, 90);
            for (a = [-1, 1], b = [-1, 1]) translate([a * nema_screw, b * nema_screw]) teardrop_2d(3.4, 90);
        }
        // far wall: a blind pocket for the end of the worm, and holes to reach the motor screws with a driver
        translate([gb_xf - worm_seat, -worm_a, gb_zw]) rotate([0, 90, 0]) linear_extrude(worm_seat + 1) teardrop_2d(worm_j + 0.35, 90);
        if (knob_on) translate([gb_xf - gb_wall - 1, -worm_a, gb_zw]) rotate([0, 90, 0]) linear_extrude(gb_wall + 2) teardrop_2d(knob_af / cos(30) + 0.6, 90);
        // (in this sketch -x is up, away from the bed).  A hole whose roof would come within
        // 1.5 mm of the rim is cut through to the rim as a slot; the cover closes it.
        translate([gb_xf - gb_wall - 1, -worm_a, gb_zw]) rotate([0, 90, 0]) linear_extrude(gb_wall + 2)
            for (a = [-1, 1], b = [-1, 1]) translate([a * nema_screw, b * nema_screw]) {
                up = gb_h - gb_zw + a * nema_screw;       // from the hole's centre to the rim
                if (up - mkey_d / 2 * sqrt(2) + min(1, mkey_d / 2 * (sqrt(2) - 1)) < 1.5)
                    hull() { circle(d = mkey_d); translate([-up - 1, -mkey_d / 2]) square([1, mkey_d]); }
                else teardrop_2d(mkey_d, 90);
            }
        // pilot holes for the screws that come through the cover
        for (p = gb_post) translate([p[0], p[1], gb_h - 11]) cylinder(d = 2.7, h = 12);
    }
}

// ---- placement ---------------------------------------------------------------
module place_gearbox()   { translate([0, gb_front, 0]) rotate([90, 0, 0]) children(); }
// rot turns the worm about its axis, seen from the motor end as before
module worm_placed(rot)  { translate([worm_xt, Yw, -worm_a]) rotate([0, 90, 0]) rotate(-rot) worm(); }
module knob_placed(rot)  { translate([gb_xf - gb_wall - knob_gap - knob_h, Yw, -worm_a]) rotate([0, 90, 0]) rotate(-rot) knob(); }
module wheel_placed(rot) { translate([CA[0], Yw + wheel_w / 2, 0]) rotate([90, 0, 0]) rotate(rot) worm_wheel(); }
module motor_placed(shaft = true) {
    if (worm_drive) translate([motor_face_x, Yw, -worm_a]) rotate([0, 90, 0]) nema17_dummy(shaft);
    else translate([motor_pos[0], Yc, motor_pos[1]]) rotate([-90, 0, 0]) nema17_dummy(shaft);
}
