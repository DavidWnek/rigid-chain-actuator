// ---------------------------------------------------------------------------
//  Sprockets, the two gears that keep them in step, and the motor pinion.
// ---------------------------------------------------------------------------

// D shaped drive key: only goes together one way, so the two sprockets
// cannot be assembled out of step.  The flat faces +X at rotation 0.
module key_2d(clr = 0) {
    intersection() {
        circle(d = key_d + clr);
        translate([-key_d, -key_d]) square([key_d + key_d / 2 - key_flat + clr / 2, 2 * key_d]);
    }
}

// Sprocket outline.  A seat is centred on +X at rotation 0.
module sprocket_2d() {
    difference() {
        union() {
            polygon([for (i = [0:N - 1]) Rp * [cos(i * 360 / N), sin(i * 360 / N)]]);
            for (i = [0:N - 1]) rotate(i * 360 / N)
                intersection() {
                    circle(r = R_tip);
                    translate([Rp, 0]) circle(r = P - r_seat);
                    rotate(360 / N) translate([Rp, 0]) circle(r = P - r_seat);
                }
        }
        for (i = [0:N - 1]) rotate(i * 360 / N) translate([Rp, 0]) circle(r = r_seat);
    }
}

sprocket_t   = tC - 0.6;                          // disc thickness
hub_r        = min(Rp * cos(180 / N) - r_e - 1.2 * k, 16 * k);  // clears the chain's side layers
cavity       = W + 2 * side_clear;                      // between the side plates
// The disc runs in the chain's centre layer, part way across the cavity.  A
// hub under it would leave the disc hanging in the air on the print bed, so
// that length is a boss on the drive-side plate instead and the disc prints
// flat on the bed with its hub on top.
sp_boss_h    = side_clear + a_mid - 0.3 - sprocket_t / 2;   // boss on the drive-side plate
sp_hub_len   = cavity - 0.6 - sp_boss_h;                    // disc and hub together

// Sprocket, printed as drawn.  z = 0 is the disc face that runs against the
// boss on the drive-side plate; the hub points at the plain plate.
module sprocket() {
    difference() {
        union() {
            cylinder(r = hub_r, h = sp_hub_len);
            linear_extrude(sprocket_t) sprocket_2d();
        }
        translate([0, 0, -1]) linear_extrude(sp_hub_len + 2) key_2d(0.3);
    }
}

// ---- involute gears --------------------------------------------------------

function inv_deg(a) = tan(a) * 180 / PI - a;

// ha and hf are the tooth height above and below the pitch circle, in modules.
// pa is the pressure angle of the flank on the anticlockwise side of the tooth
// and pa2 of the other one (the same unless given).
function gear_flank(T, m, pa, bl, ha, hf, n = 10) =
    let (r = m * T / 2, rb = r * cos(pa), ra = r + ha * m, rf = r - hf * m,
         g = 90 / T + inv_deg(pa) - bl / (2 * r) * 180 / PI,
         r0 = max(rb, rf))
    concat([[rf - 0.2, g]], [for (i = [0:n]) let (R = r0 + (ra - r0) * i / n) [R, g - inv_deg(acos(rb / R))]]);
function gear_tooth(T, m, pa, bl, ha = 1, hf = 1.25, pa2 = undef) =
    let (up = gear_flank(T, m, pa, bl, ha, hf),
         dn = gear_flank(T, m, is_undef(pa2) ? pa : pa2, bl, ha, hf))
    concat([for (q = up) q[0] * [cos(q[1]), sin(q[1])]],
           [for (i = [len(dn) - 1:-1:0]) dn[i][0] * [cos(-dn[i][1]), sin(-dn[i][1])]]);

// A tooth is centred on +X at rotation 0.
module gear_2d(T, m, pa = 20, bl = 0.15, ha = 1, hf = 1.25, pa2 = undef) {
    rf = m * T / 2 - hf * m;
    circle(r = rf);
    for (i = [0:T - 1]) rotate(i * 360 / T) polygon(gear_tooth(T, m, pa, bl, ha, hf, pa2));
}

module hex_2d(af) { circle(d = af / cos(30), $fn = 6); }

// bore that pushes onto the motor's D shaft
module motor_bore_2d() {
    intersection() {
        circle(d = motor_shaft_d + 0.2);
        if (motor_shaft_flat > 0)
            translate([-motor_shaft_d, -motor_shaft_d / 2 - 0.1]) square([2 * motor_shaft_d, motor_shaft_flat + 0.2]);
    }
}

// Sync gear with its shaft, printed gear down.
//   gear -> thrust shoulder -> journal (drive-side plate and its boss) -> D key (sprocket) -> end journal (plain plate)
// key_rot turns the key relative to the gear teeth.
module gear_shaft(key_rot = 0) {
    z1 = gearW;
    z2 = z1 + gear_gap;
    z3 = z2 + plateT + sp_boss_h;              // the journal runs on through the sprocket boss
    z4 = z2 + plateT + cavity - 0.3;           // 0.3 end float so the shaft cannot bind between the plates
    z5 = z4 + plateT - k;
    difference() {
        union() {
            linear_extrude(z1) gear_2d(gear_T, gear_m);
            cylinder(d = shaft_d + 5 * k, h = z2);
            cylinder(d = shaft_d, h = z3);
            rotate(key_rot) linear_extrude(z4) key_2d();
            cylinder(d = shaft_end, h = z5);
        }
        // hexagonal socket: turns on the round stub of the cover, or takes the
        // drive stub of the worm wheel
        translate([0, 0, -1]) linear_extrude(gearW - 2 * k + 1) hex_2d(shaft_end + 0.4);
        // timing mark: build with the two marks pointing at each other
        rotate(-90 / gear_T) translate([gear_m * gear_T / 2 - 1.25 * gear_m - 3 * k, 0, -1]) cylinder(d = 2 * k, h = z1 + 2);
        // lightening holes
        lr = (gear_m * gear_T / 2 - 1.25 * gear_m + (shaft_d + 5 * k) / 2) / 2;
        ld = gear_m * gear_T / 2 - 1.25 * gear_m - (shaft_d + 5 * k) / 2 - 8 * k;
        if (ld > 6 * k) for (i = [0:5]) rotate(i * 60 + 30) translate([lr, 0, -1]) cylinder(d = min(ld, lr * 0.8), h = z1 + 2);
    }
}

// Motor pinion.  Pushes onto the motor's D shaft and is trapped between the
// drive-side plate and the cover, so it needs no set screw.
module pinion() {
    difference() {
        linear_extrude(gearW) gear_2d(pinion_teeth, gear_m);
        translate([0, 0, -1]) linear_extrude(gearW + 2) motor_bore_2d();
    }
}

// ---- worm drive ---------------------------------------------------------------
// A single start worm on the motor shaft turns a helical wheel that plugs into
// sync gear A.  In the plane through the worm's axis the pair is a rack and a
// spur gear, so the wheel uses the same involute as the other gears; its teeth
// are twisted by the worm's lead angle.
//
// The worm prints standing on its far end, so one side of the thread always
// faces the bed.  The thread is a buttress: that side leans at 45 degrees,
// which prints without support, and the side that faces up is steep.  The load
// on the column pushes the worm towards its far end, so it is the steep,
// cleanly printed side that carries it.
worm_drive = drive == "worm";
wm        = gear_m;                         // module
w_pa      = 20;                             // pressure angle of the side that carries the load
w_pa_bed  = 45;                             // and of the side that faces the bed
w_ha      = 0.8;                            // tooth height above the pitch line, in modules
w_hf      = 1.0;                            // and below it
w_bl      = 0.2;                            // backlash taken off the worm's thread
wp        = PI * wm;                        // axial pitch, which is also the lead
worm_root = max(motor_shaft_d + 5.2, 10.2 * k);   // at least 2.6 mm of plastic round the motor shaft
worm_d    = worm_root + 2 * w_hf * wm;      // pitch diameter
worm_od   = worm_d + 2 * w_ha * wm;
worm_gam  = atan(wm / worm_d);              // lead angle
wheel_d   = wm * worm_teeth;
wheel_od  = wheel_d + 2 * w_ha * wm;
worm_a    = (worm_d + wheel_d) / 2 + 0.1;   // centre distance
wheel_w   = max(gearW, round(0.7 * worm_d));
wheel_tw  = wheel_w * tan(worm_gam) / (wheel_d / 2) * 180 / PI;   // twist of the wheel's teeth over its width, degrees

// the motor, and the size of the gearbox that hangs on it (the cover has to reach down past it)
nema        = 42.3;                       // NEMA 17 body, square
nema_screw  = 15.5;                       // its M3 screws, from the shaft
motor_len   = 40;                         // body length (picture and enclosure only)
motor_boss  = 2.5;                        // the pilot boss on the motor's face, plus a little air
motor_shaft_len = 24;
gb_wall     = 4 * ks;
gb_post_d   = 8.5 * ks;
gb_post_z   = nema / 2 + 0.25 + gb_wall + 1.25 * ks;      // the case's screws, above and below the worm's axis
gb_low      = -worm_a - gb_post_z - gb_post_d / 2;        // lowest point of the case

// Cross section of the worm, square to its axis.  The thread is centred on +X
// at the pitch line.  Going round by th is the same as going wp * th / 360
// down the axis, towards the bed.
function worm_r(th) =
    let (e = wp * th / 360, half = (wp / 2 - w_bl) / 2)
    min(worm_od / 2, max(worm_root / 2,
        worm_d / 2 + min((half - e) / tan(w_pa_bed), (half + e) / tan(w_pa))));
module worm_2d() { polygon([for (th = [-180:3:177]) worm_r(th) * [cos(th), sin(th)]]); }

// Angle of the key relative to the gear teeth so that both shafts can use the
// same print and the two chains still meet half a pitch out of step.
function key_rot() = 90 / N - 90 / gear_T;
