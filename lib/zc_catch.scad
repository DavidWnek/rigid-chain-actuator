// ---------------------------------------------------------------------------
//  Overspeed catch.
//
//  The worm holds the column with the motor off, but only while the worm
//  wheel's teeth and its three dogs are whole.  If either breaks, or if the
//  motor of a pinion drive lets go, nothing else stops the column running
//  down.  The catch does: it locks the sprocket shafts when they turn
//  downwards faster than they ever should.
//
//  A small pinion meshes with sync gear B, so it is on the sprocket side of
//  everything in the drive that can fail, and it turns several times faster
//  than the sprockets.  It is one piece with a rotor that carries two pawls
//  inside a fixed cup with ratchet teeth.  A printed leaf spring on each pawl
//  holds it in against the rotor's hub.  Above the trip speed the pawls swing
//  out, the first tooth they meet stops them, and the push of the tooth holds
//  them out.  The teeth only catch in the falling direction: drive the column
//  up a little and the springs pull the pawls back in.
//
//  It sits beside shaft B rather than on it because, on a small machine, the
//  motor lies across the cover there.
//
//  Rotor model, as printed:  z = 0 is the pinion's face next to the drive-side
//  plate, and it rises through the cover to the pawls.  Seen from above, the
//  rotor turns anticlockwise when the column falls.
//  Cup model, as printed:  floor on the bed, open side up (towards the cover).
// ---------------------------------------------------------------------------

catch_on = overspeed_catch;

// ---- the pinion, and where it meshes ------------------------------------------
c_T    = max(12, ceil((bore_d + 6.6) / gear_m + 2.5));   // enough teeth to leave a wall round the axle's tube
c_rp   = gear_m * c_T / 2;
c_ra   = c_rp + gear_m;
c_rf   = c_rp - 1.25 * gear_m;
c_d    = gear_m * (gear_T + c_T) / 2;                     // from shaft B
// midway between the two cover bolts on that side, which leaves the cup the most room
c_z    = min((bolts[2][1] + bolts[4][1]) / 2, 0.8 * c_d);
c_x    = -CA[0] + sqrt(c_d * c_d - c_z * c_z);
c_ang  = atan2(c_z, c_x + CA[0]);                         // seen from shaft B
c_ratio = gear_T / c_T;

// ---- across the rotor -----------------------------------------------------------
c_rh    = (sb_pocket / 2 + 2) * ks;                       // hub, with the bearings in it
c_eye   = (pinD + pin_free) / 2 + 1.7 * ks;               // the pawl's eye round its pivot pin
c_rpi   = c_rh + 0.8;                                     // inside of the pawls' zone
c_rpv   = c_rpi + c_eye;                                  // pivot pins
c_rpo   = c_rpv + c_eye;                                  // outside of a pawl at rest
c_rai   = c_rpo - 1.5 * c_eye;                            // inside of its arm
c_key_r = c_rai - 0.5;                                    // lumps on the hub that stop a pawl going on upside down
c_gap   = 0.7 * ks;                                       // air between a resting pawl and the teeth
c_rt    = c_rpo + c_gap;                                  // tips of the ratchet teeth
c_th    = 2.4 * ks;                                       // their height
c_rr    = c_rt + c_th;                                    // and roots
c_Rh    = c_rr + 2.6 * ks;                                // outside of the cup
c_rdisc = max(c_rpo, c_rf + 1);                           // the disc the pawls lie on
c_Nt    = let (n = floor(2 * PI * c_rt / (9 * ks))) n % 2 == 0 ? n - 1 : n;   // odd, so the two pawls meet teeth half a pitch apart
c_land  = 0.3;                                            // flat top of a ratchet tooth, as a share of the pitch
c_under = 0.1;                                            // how far a stop face leans over, likewise
c_bulge = 0.4 * (c_rr - c_rpo) + 0.4;                     // how far the middle of a pawl's spring stands off the hub
c_beta  = 80;                                             // a pawl's arm reaches this far round from its pivot, ahead of it
c_gt    = 85;                                             // and its spring this far behind

// ---- along the rotor ------------------------------------------------------------
c_tp    = 8 * ks;                                         // pawl thickness
c_rim   = max(6 * ks, pinD + 2.5);                         // the disc's edge, deep enough to grip the pivot pins
c_zn    = gearW + gear_gap + plateT + 0.5;                // just outside the cover
c_zd    = c_zn + (c_rdisc - c_rf) + c_rim;                // top of the disc
c_ztop  = c_zd + c_tp + 0.6;                              // top of the hub
c_tf    = 3 * ks;                                         // floor of the cup
c_Y0    = Yo + gear_gap;                                  // global Y of the rotor's z = 0
c_Yf    = c_Y0 + c_ztop + ring_h;                         // inside of the cup's floor
c_Yout  = c_Yf + c_tf;                                    // outside of it
c_H     = c_Yout - Yc;                                    // the cup, floor to rim
c_pin_in  = c_rim - 0.6;                                  // how far a pivot pin goes into the disc
c_pin_len = floor(c_pin_in + 0.3 + c_tp);                    // a little short of the pawl's top, to stay off the cup's floor
tube_catch = gear_gap + c_ztop - 2 * sb_w;                // spacer from the drive-side plate to the rotor's bearings
spacer_lens = concat(spacer_gb, catch_on ? [tube_catch] : []);   // every printed spacer tube (see zc_gearbox.scad)
c_pil_r = axle_hole / 2 + 3.5 * ks;                       // pillar round the axle, between the side plates
c_hole_r = c_ra + 0.6;                                    // the cover's hole, which the pinion passes through
function catch_axle_len() = ceil((Yo + c_Yout + 2 * axle_stick) / 5) * 5;

// Two countersunk screws go down wells in ears on the cup and cut their own
// thread in the cover, so the whole catch comes off from outside.  One ear
// points at shaft B and one above it: there is cover under both, and a motor
// that lies along the housing passes below them.
c_ear_d = 6.4 + 3.6 * ks;                                  // room for the screw's head, and a wall round it
c_ear_r = max(c_Rh + 1.5, c_rr + 1.6 + 3.2);               // far enough out to leave a wall between the head and the teeth
c_ear_t = 4;                                               // plastic under a screw's head
c_ear_a = [for (s = [-80, 0]) atan2(-c_z, -CA[0] - c_x) + s];
c_ears  = [for (a = c_ear_a) [c_x, c_z] + c_ear_r * [cos(a), sin(a)]];
c_screw = min(12, floor((c_ear_t + plateT - 0.5) / 2) * 2);  // M3 length: through the ear and most of the way through the cover

// ---- when it trips ---------------------------------------------------------------
// Three turning moments act on a pawl about its pivot: the spring's, which
// holds it in; its own weight, which helps or hinders as the rotor turns; and
// the outward pull of the spin.  The spring is set to hold catch_hold times
// the pawl's weight, so that it cannot flop out at rest, and the pawl catches
// once the spin overcomes that.
c_arm_a = (c_beta * PI / 180) * (c_rpo * c_rpo - c_rai * c_rai) / 2;          // area of the arm, mm2
c_rg    = (2 / 3) * (pow(c_rpo, 3) - pow(c_rai, 3)) / (c_rpo * c_rpo - c_rai * c_rai)
          * sin(c_beta / 2) / (c_beta / 2 * PI / 180);                         // its centre of mass, from the axle
c_m     = 1.24e-6 * c_arm_a * c_tp;                                            // kg, in PLA
c_GP    = norm(c_rg * [cos(c_beta / 2), sin(c_beta / 2)] - [c_rpv, 0]);        // centre of mass from the pivot, mm
c_Mg    = c_m * 9.81 * c_GP;                                                   // weight's largest moment, N mm
c_Ms    = catch_hold * c_Mg;                                                   // the spring's, at rest
c_larm  = c_rpv * sin(c_gt);                                                   // lever of the spring's foot about the pivot
c_lb    = max(2, 0.25 * c_tp);                                                 // the leaf: height,
c_lL    = (c_gt * PI / 180) * (c_rh + 0.5 + 0.6 * c_bulge);                    // length, about,
c_d0aim = 2 * ks;                                                              // how far it should be bent at rest,
c_lt    = max(0.45, round(pow(4 * (c_Ms / c_larm) * pow(c_lL, 3) / (2300 * c_lb * c_d0aim), 1 / 3) * 20) / 20);   // thickness that gives that,
c_lk    = 2300 * c_lb * pow(c_lt, 3) / (4 * pow(c_lL, 3));                     // stiffness at its foot, N/mm (E = 2300 MPa)
c_d0    = (c_Ms / c_larm) / c_lk;                                              // and how far it really is bent
// by the time a pawl has reached half way up a tooth, the spring is bent further and pushes harder
c_swing = (c_gap + 0.5 * c_th) / (c_rpv * sin(c_beta));                        // radians
c_stiff = 1 + c_swing * c_larm / c_d0;
c_w_trip = sqrt(c_Ms * c_stiff / (c_m * c_rg / 1000 * c_rpv * sin(c_beta / 2)));   // rotor speed, rad/s
catch_trip_v = c_w_trip / c_ratio * N * P / (2 * PI);                          // column speed, mm/s
catch_trip_rpm = catch_trip_v / travel_per_motor_rev * 60;                     // and what the motor would be doing

// Clear air between the motor (with any brake on its back) and the cup or its
// ears, in the plane of the cover.  The motor is a box: lying along X beside
// the cover on a worm drive, standing on the cover otherwise.
function c_box_gap(p, r, b) = norm([max(b[0] - p[0], 0, p[0] - b[1]), max(b[2] - p[1], 0, p[1] - b[3])]) - r;
function catch_motor_box() = worm_drive
    ? [motor_face_x, motor_face_x + motor_len + motor_brake, -worm_a - nema / 2, -worm_a + nema / 2]
    : [motor_pos[0] - nema / 2, motor_pos[0] + nema / 2, motor_pos[1] - nema / 2, motor_pos[1] + nema / 2];
function catch_motor_gap() = min(concat([c_box_gap([c_x, c_z], c_Rh, catch_motor_box())],
                                        [for (p = c_ears) c_box_gap(p, c_ear_d / 2, catch_motor_box())]));

// ---- parts -----------------------------------------------------------------------
function c_polar(r, a) = r * [cos(a), sin(a)];

// One pawl at rest in the rotor's frame, pivot on +X.  Its arm reaches
// anticlockwise from the pivot, because that is the way the rotor turns in a
// fall seen from its hub end, and a pawl only jams if its tip leads.
//
// The spring is a leaf that runs back from the eye and bears on the hub.  It
// is drawn as it sits once fitted ("free" = false) or as printed, which is
// that shape less the bend the hub puts into it.  At rest it stands clear of
// the hub in the middle (c_bulge), because the middle moves in as the pawl
// swings out and a leaf that wrapped round the hub would stiffen.
function c_leaf_th(u)   = c_lt * (1 + max(0, 1 - u / 0.2));         // twice as thick at the root, over the first fifth
function c_leaf_bend(u) = (c_d0 + 0.1) * (3 * u * u - u * u * u) / 2;   // a cantilever pushed at its end
function c_leaf_r(u, free) = c_rh + 0.1 + c_lt / 2 + (c_rpi + 0.6 - c_rh) * (1 - u)
                             + 4 * (c_bulge - (c_rpi + 0.6 - c_rh) / 2) * u * (1 - u)
                             - (free ? c_leaf_bend(u) : 0);
module catch_leaf_2d(free = true) {
    n = 32;
    pts_o = [for (i = [0:n]) let (u = i / n) c_polar(c_leaf_r(u, free) + c_leaf_th(u) / 2, -u * c_gt)];
    pts_i = [for (i = [n:-1:0]) let (u = i / n) c_polar(c_leaf_r(u, free) - c_leaf_th(u) / 2, -u * c_gt)];
    polygon(concat(pts_o, pts_i));
    translate(c_polar(c_leaf_r(1, free), -c_gt)) circle(d = c_lt, $fn = 12);
}
module catch_pawl_2d() {
    difference() {
        union() {
            translate([c_rpv, 0]) circle(r = c_eye);
            ring_sector(c_rai, c_rpo, 0, c_beta);
            // a foot near the tip that rests on the hub
            ring_sector(c_rh + 0.1, c_rai + 0.1, c_beta - 14, c_beta - 3);
        }
        translate([c_rpv, 0]) circle(d = pinD + pin_free);
    }
}
module catch_pawl(free = true) {
    linear_extrude(c_tp) catch_pawl_2d();
    linear_extrude(c_lb) catch_leaf_2d(free);
}

// The space inside the cup, in the rotor's frame.  Each tooth has a flat
// top, then a ramp out to the root of the next one's stop face.  A pawl whose
// tip has swung out runs into the stop face, which leans over it (c_under) so
// the load pulls it further in; turned the other way the ramps push it back.
function c_void() = [for (i = [0:c_Nt - 1], j = [0:5])
    let (p = 360 / c_Nt, a0 = i * p, u = (j - 1) / 4)
    j == 0 ? c_polar(c_rt, a0) : c_polar(lerp(c_rt, c_rr, u), a0 + lerp(c_land, 1 + c_under, u) * p)];

// Pinion, neck, disc and hub in one piece.  The teeth run up through the cover
// into a cone that carries the disc, so nothing overhangs by more than 45
// degrees.  Two bearings push into the hub from the top.
module catch_rotor() {
    seat_h = 1.2;
    cone_h = (sb_seat - bore_d) / 2;
    difference() {
        union() {
            linear_extrude(c_zn + min(c_ra, c_rdisc) - c_rf) gear_2d(c_T, gear_m);
            translate([0, 0, c_zn]) cylinder(r1 = c_rf, r2 = c_rdisc, h = c_rdisc - c_rf);
            translate([0, 0, c_zd - c_rim - eps]) cylinder(r = c_rdisc, h = c_rim + eps);
            translate([0, 0, c_zd - eps]) cylinder(r = c_rh, h = c_ztop - c_zd + eps);
            // A pawl put on upside down would face the wrong way and never lock.  These
            // two lumps on the hub sit under the arm of a pawl that is the right way up,
            // above the height of its spring, and in the way of the spring of one that is not.
            for (a = [0, 180]) rotate(a) hull() {
                translate([0, 0, c_zd + 0.3 + c_lb + 0.7]) linear_extrude(eps) ring_sector(c_rh - 0.2, c_rh + eps, 15, 60);
                translate([0, 0, c_zd + 0.3 + c_lb + 0.7 + c_key_r - c_rh]) linear_extrude(c_ztop - (c_zd + 0.3 + c_lb + 0.7 + c_key_r - c_rh)) ring_sector(c_rh - 0.2, c_key_r, 15, 60);
            }
        }
        translate([0, 0, -1]) cylinder(d = bore_d, h = c_ztop + 2);
        translate([0, 0, c_ztop - 2 * sb_w]) cylinder(d = sb_pocket, h = 2 * sb_w + 1);
        // below the pocket a ledge that touches only the outer ring, then in to the bore
        translate([0, 0, c_ztop - 2 * sb_w - seat_h]) cylinder(d = sb_seat, h = seat_h + eps);
        translate([0, 0, c_ztop - 2 * sb_w - seat_h - cone_h]) cylinder(d1 = bore_d, d2 = sb_seat, h = cone_h + eps);
        for (a = [0, 180]) rotate(a) translate([c_rpv, 0, c_zd - c_pin_in]) cylinder(d = pinD + pin_grip, h = c_pin_in + 1);
    }
}
// pawls and their pins, as they sit on the rotor
module catch_pawls() {
    for (a = [0, 180]) rotate(a) {
        translate([0, 0, c_zd + 0.3]) catch_pawl(false);
        color("#c8c8c8") translate([c_rpv, 0, c_zd - c_pin_in]) cylinder(d = pinD, h = c_pin_len);
    }
}

// The cup: ratchet teeth round the inside, a ring on the floor that stands
// against the outer bearing, and the axle's hole.  Its frame is the machine's
// (x = X, y = Z), which is the rotor's seen from the other side, so the teeth
// are mirrored here.
module catch_cup() {
    ears = [for (a = c_ear_a) c_ear_r * [cos(a), sin(a)]];
    difference() {
        union() {
            cylinder(r = c_Rh, h = c_H);
            for (i = [0:len(ears) - 1]) hull() {
                translate(ears[i]) cylinder(d = c_ear_d, h = c_H);
                rotate(c_ear_a[i]) translate([c_Rh - c_ear_d / 2, 0, 0]) cylinder(d = c_ear_d * 1.6, h = c_H);
            }
        }
        translate([0, 0, c_tf]) linear_extrude(c_H) mirror([0, 1]) polygon(c_void());
        // screws go in from the floor end, down a well.  Its end is a cone, which
        // suits a countersunk head and prints without support.
        for (p = ears) translate([p[0], p[1], 0]) {
            translate([0, 0, -1]) cylinder(d = 6.4, h = c_H - c_ear_t + 1);
            translate([0, 0, c_H - c_ear_t - eps]) cylinder(d1 = 6.4, d2 = 3.4, h = 1.5);
            cylinder(d = 3.4, h = c_H + 1);
        }
        translate([0, 0, -1]) cylinder(d = axle_hole, h = c_tf + ring_h + 2);
    }
    translate([0, 0, c_tf - eps]) difference() {
        cylinder(d = tube_od, h = ring_h + eps);
        translate([0, 0, -1]) cylinder(d = axle_hole, h = ring_h + 3);
    }
}

// rotor and pawls on one plate
module catch_plate() {
    catch_rotor();
    // a pawl reaches from its spring, about c_rh below its pivot, to its arm's end, c_rpo above
    for (y = [-c_rpo - 1.5, c_rh + 2.5]) translate([c_rdisc + 3, y, 0]) catch_pawl(true);
}

// ---- placement ----------------------------------------------------------------
// rot is the angle of a pinion tooth seen from the machine's front, like the gears'
module catch_rotor_placed(rot) {
    translate([c_x, c_Y0, c_z]) rotate([-90, 0, 0]) rotate(-rot) { catch_rotor(); catch_pawls(); }
}
module catch_cup_placed() { translate([c_x, c_Yout, c_z]) rotate([90, 0, 0]) catch_cup(); }
module catch_hardware() {
    color("#b8bcc4") along_y(c_x, -Yo - axle_stick, c_z) cylinder(d = axle_d, h = Yo + c_Yout + 2 * axle_stick);
    color("#70757d") along_y(c_x, c_Y0 + c_ztop - 2 * sb_w, c_z) ring_part(sb_id, sb_od, 2 * sb_w);
    color("#e6e2d8") along_y(c_x, Yo, c_z) tube(tube_catch);
}
