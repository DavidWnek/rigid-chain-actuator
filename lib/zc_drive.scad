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

sprocket_t   = t_center - 0.6;                          // disc thickness
hub_r        = min(Rp * cos(180 / N) - r_e - 1.2, 16);  // clears the chain's side layers
cavity       = W + 2 * side_clear;                      // between the side plates
hub_len      = cavity - 0.6;

// Sprocket, printed flat.  z = 0 is the hub face that runs against the drive-side plate.
module sprocket() {
    z_disc = (side_clear + a_mid) - 0.3 - sprocket_t / 2;
    difference() {
        union() {
            cylinder(r = hub_r, h = hub_len);
            translate([0, 0, z_disc]) linear_extrude(sprocket_t) sprocket_2d();
        }
        translate([0, 0, -1]) linear_extrude(hub_len + 2) key_2d(0.3);
    }
}

// ---- involute gears --------------------------------------------------------

function inv_deg(a) = tan(a) * 180 / PI - a;

function gear_tooth(T, m, pa, bl) =
    let (r = m * T / 2, rb = r * cos(pa), ra = r + m, rf = r - 1.25 * m,
         g = 90 / T + inv_deg(pa) - bl / (2 * r) * 180 / PI,
         r0 = max(rb, rf), n = 10,
         up = [for (i = [0:n]) let (R = r0 + (ra - r0) * i / n, th = g - inv_deg(acos(rb / R))) R * [cos(th), sin(th)]],
         dn = [for (i = [n:-1:0]) let (R = r0 + (ra - r0) * i / n, th = -(g - inv_deg(acos(rb / R)))) R * [cos(th), sin(th)]])
    concat([(rf - 0.2) * [cos(g), sin(g)]], up, dn, [(rf - 0.2) * [cos(-g), sin(-g)]]);

// A tooth is centred on +X at rotation 0.
module gear_2d(T, m, pa = 20, bl = 0.15) {
    rf = m * T / 2 - 1.25 * m;
    circle(r = rf);
    for (i = [0:T - 1]) rotate(i * 360 / T) polygon(gear_tooth(T, m, pa, bl));
}

// Sync gear with its shaft, printed gear down.
//   gear -> thrust shoulder -> journal (drive-side plate) -> D key (sprocket) -> end journal (plain plate)
// key_rot turns the key relative to the gear teeth.
module gear_shaft(key_rot = 0) {
    z1 = gear_w;
    z2 = z1 + gear_gap;
    z3 = z2 + plate_t;
    z4 = z3 + cavity - 0.3;                     // 0.3 end float so the shaft cannot bind between the plates
    z5 = z4 + plate_t - 1;
    difference() {
        union() {
            linear_extrude(z1) gear_2d(gear_T, gear_m);
            cylinder(d = shaft_d + 5, h = z2);
            cylinder(d = shaft_d, h = z3);
            rotate(key_rot) linear_extrude(z4) key_2d();
            cylinder(d = shaft_end, h = z5);
        }
        // socket for the stub on the cover
        translate([0, 0, -1]) cylinder(d = shaft_end + 0.4, h = gear_w - 1);
        // timing mark: build with the two marks pointing at each other
        rotate(-90 / gear_T) translate([gear_m * gear_T / 2 - 1.25 * gear_m - 3, 0, -1]) cylinder(d = 2, h = z1 + 2);
        // lightening holes
        lr = (gear_m * gear_T / 2 - 1.25 * gear_m + (shaft_d + 5) / 2) / 2;
        ld = gear_m * gear_T / 2 - 1.25 * gear_m - (shaft_d + 5) / 2 - 8;
        if (ld > 6) for (i = [0:5]) rotate(i * 60 + 30) translate([lr, 0, -1]) cylinder(d = min(ld, lr * 0.8), h = z1 + 2);
    }
}

// Motor pinion.  Pushes onto the motor's D shaft and is trapped between the
// drive-side plate and the cover, so it needs no set screw.
module pinion() {
    difference() {
        linear_extrude(gear_w) gear_2d(pinion_teeth, gear_m);
        translate([0, 0, -1]) linear_extrude(gear_w + 2) intersection() {
            circle(d = motor_shaft_d + 0.2);
            if (motor_shaft_flat > 0)
                translate([-motor_shaft_d, -motor_shaft_d / 2 - 0.1]) square([2 * motor_shaft_d, motor_shaft_flat + 0.2]);
        }
    }
}

// Angle of the key relative to the gear teeth so that both shafts can use the
// same print and the two chains still meet half a pitch out of step.
function key_rot() = 90 / N - 90 / gear_T;
