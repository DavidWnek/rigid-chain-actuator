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
sp_hub_len   = cavity - 0.3 - sp_boss_h - ring_h;           // disc and hub together: up to the face of its bearing

// A pocket for a 608 that opens downwards on the print bed.  Its ceiling
// closes in at 45 degrees from the rim, so it prints without support, and the
// bearing's outer ring seats on the start of that cone.  d is the hole that is
// left at the top.
module pocket_down(d = bore_d) {
    translate([0, 0, -eps]) cylinder(d = sb_pocket, h = sb_w + eps);
    translate([0, 0, sb_w - eps]) cylinder(d1 = sb_pocket, d2 = d, h = (sb_pocket - d) / 2 + eps);
}

// The key's hole in the sprocket stops short of the bearing pocket.  Where the
// key is wider than the bearing's seat the hole closes in to it at 45 degrees
// and leaves a web for the bearing to sit on.
sp_key_d   = key_d + 0.3;
sp_cone_h  = max(0, (sp_key_d - sb_seat) / 2);
sp_web     = sp_cone_h > 0 ? 1.5 * ks : 0;
sp_key_len = sp_hub_len - sb_w - sp_web - sp_cone_h;        // how far the key goes in

// Sprocket, printed as drawn.  z = 0 is the disc face that runs against the
// boss on the drive-side plate; the hub points at the plain plate and carries
// a bearing in its end.
module sprocket() {
    difference() {
        union() {
            cylinder(r = hub_r, h = sp_hub_len);
            linear_extrude(sprocket_t) sprocket_2d();
        }
        translate([0, 0, -1]) linear_extrude(sp_key_len + 1) key_2d(0.3);
        if (sp_cone_h > 0) translate([0, 0, sp_key_len - eps]) intersection() {
            cylinder(d1 = sp_key_d, d2 = sb_seat, h = sp_cone_h + 2 * eps);
            linear_extrude(sp_cone_h + 1) key_2d(0.3);
        }
        translate([0, 0, sp_key_len - eps]) cylinder(d = sb_seat, h = sp_hub_len);
        translate([0, 0, sp_hub_len - sb_w]) cylinder(d = sb_pocket, h = sb_w + 1);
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

// The worm wheel drives sync gear A through three dogs that plug into its
// face, round the bearing.
dog_ri   = sb_pocket / 2 + 2.4;
dog_ro   = dog_ri + min(4 * k, 10);        // their sockets' ceilings are bridged, so no wider than a bridge
dog_len  = min(gearW - 2.5 * k, 6 * k);
dog_ang  = 56;
module dogs_2d(clr = 0) {
    for (i = [0:2]) rotate(i * 120 - dog_ang / 2)
        offset(delta = clr) ring_sector(dog_ri, dog_ro, 0, dog_ang);
}

gear_hub_r = max(shaft_d / 2 + 2.5 * k, sb_pocket / 2 + 3.5);   // boss between the gear and the drive-side plate
gear_web_r = max(gear_hub_r, dog_ro + 2 * k);                   // solid middle of the gear

// Sync gear with its shaft, printed gear down.
//   gear (bearing in its face) -> boss -> round shaft (through the drive-side plate and its boss) -> D key (sprocket)
// The shaft is hollow: the axle and its spacer tube pass through it without
// touching.  key_rot turns the key relative to the gear teeth.
gs_z2 = gearW + gear_gap;                       // the drive-side plate's outer face
gs_z3 = gs_z2 + plateT + sp_boss_h;             // the sprocket's disc starts just past here
gs_z4 = gs_z3 + 0.3 + sp_key_len - 0.6;         // end of the key, short of the sprocket's web or bearing
gs_zc = gs_z2 - 0.4;                            // the boss stops just short of the plate, then tapers into its bore
module gear_shaft(key_rot = 0) {
    z1 = gearW;
    rf = gear_m * gear_T / 2 - 1.25 * gear_m;
    difference() {
        union() {
            linear_extrude(z1) gear_2d(gear_T, gear_m);
            cylinder(r = gear_hub_r, h = gs_zc);
            translate([0, 0, gs_zc - eps]) cylinder(r1 = gear_hub_r, r2 = shaft_d / 2, h = gear_hub_r - shaft_d / 2);
            cylinder(d = shaft_d, h = gs_z3);
            rotate(key_rot) linear_extrude(gs_z4) key_2d();
        }
        pocket_down();
        translate([0, 0, -1]) cylinder(d = bore_d, h = gs_z4 + 2);
        // the end of the shaft may touch the sprocket's bearing, but only its outer ring
        translate([0, 0, gs_z4 - 1]) cylinder(d1 = bore_d, d2 = bore_d + 2.4, h = 1.2);
        // sockets for the worm wheel's dogs
        translate([0, 0, -1]) linear_extrude(dog_len + 1.5) dogs_2d(0.25);
        // timing mark: build with the two marks pointing at each other
        rotate(-90 / gear_T) translate([rf - 3 * k, 0, -1]) cylinder(d = 2 * k, h = z1 + 2);
        // lightening holes
        lr = (rf + gear_web_r) / 2;
        ld = rf - gear_web_r - 8 * k;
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
worm_root = max(motor_shaft_d + 5.2, 10.2 * k, sb_id + 4.4);   // at least 2.2 mm of plastic round the motor shaft and the pin
worm_d    = worm_root + 2 * w_hf * wm;      // pitch diameter
worm_od   = worm_d + 2 * w_ha * wm;
worm_gam  = atan(wm / worm_d);              // lead angle
wheel_d   = wm * worm_teeth;
wheel_od  = wheel_d + 2 * w_ha * wm;
worm_a    = (worm_d + wheel_d) / 2 + 0.1;   // centre distance
wheel_w   = max(gearW, round(0.7 * worm_d));
wheel_tw  = wheel_w * tan(worm_gam) / (wheel_d / 2) * 180 / PI;   // twist of the wheel's teeth over its width, degrees

// The motor.  A NEMA 17 has tapped holes in its face and takes M3 screws from
// behind the wall; a NEMA 23 has plain holes in a flange and takes M5 bolts
// with nuts.
// [body, screws from the shaft, screw hole, pilot boss diameter, its height, body length, shaft length from the face]
motor_spec  = motor == "NEMA23" ? [56.4, 23.57, 5.3, 38.1, 1.6, 56, 20.6] : [42.3, 15.5, 3.4, 22, 2, 40, 24];
motor_m3    = motor != "NEMA23";          // screws go into the motor
nema        = motor_spec[0];
nema_screw  = motor_spec[1];
nema_hole   = motor_spec[2];
pilot_d     = motor_spec[3] + 0.5;        // hole for the pilot boss on the motor's face
motor_boss  = motor_spec[4] + 0.5;        // the boss, plus a little air
motor_len   = motor_spec[5];              // body length (picture and enclosure only)
motor_shaft_len = motor_spec[6];
// the size of the gearbox that hangs on it (the cover has to reach down past it)
gb_wall     = 4 * ks;
gb_in       = nema + (motor_m3 ? 0.5 : 1.5);              // depth inside; a little more where nuts have to go in
gb_post_d   = 8.5 * ks;
gb_post_z   = max(gb_in / 2 + gb_wall, nema / 2 + gb_post_d / 2) + 0.2;   // the case's screws, above and below the worm's axis and clear of the motor
gb_low      = -worm_a - gb_post_z - gb_post_d / 2;        // lowest point of the case

// Cross section of the worm, square to its axis.  The thread is centred on +X
// at the pitch line.  Going round by th is the same as going wp * th / 360
// down the axis, towards the bed.
// One turn of the thread, as a height above the pitch line at e along the axis.
function worm_tooth(e) = let (half = (wp / 2 - w_bl) / 2) min((half - e) / tan(w_pa_bed), (half + e) / tan(w_pa));
// The shallow flank of one turn runs on under the next turn's steep one before
// it reaches the root, so the turn above counts too.  Leaving it out cut a
// small step into the root, which was an overhang the whole way up.
function worm_r(th) =
    let (e = wp * th / 360)
    min(worm_od / 2, max(worm_root / 2, worm_d / 2 + max(worm_tooth(e), worm_tooth(e + wp))));
worm_fn = 120;
module worm_2d() { polygon([for (i = [0:worm_fn - 1]) let (th = -180 + 360 * i / worm_fn) worm_r(th) * [cos(th), sin(th)]]); }

// Angle of the key relative to the gear teeth so that both shafts can use the
// same print and the two chains still meet half a pitch out of step.
function key_rot() = 90 / N - 90 / gear_T;
