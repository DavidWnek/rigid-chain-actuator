// ---------------------------------------------------------------------------
//  Cap: ties the top link of each chain together and carries the globe cup.
//
//  The cap body is the lower end of a link from each chain (fork, stop face,
//  and the socket for the last finger) fused into one block, so the top of
//  the column locks exactly as every joint below it does.  It prints flat,
//  hook layer down, like a link.  The cup prints dish up and pins onto the
//  cap's tenon with a spare chain pin.
// ---------------------------------------------------------------------------

cap_top   = P / 2 + 11;          // top of the body above chain A's top pin
tenon_w   = 14;
tenon_h   = 14;
tenon_pin = 8;                   // cross pin height above the body

// lower end of a link, up to height h above its lower pin
module link_lower(h) {
    difference() {
        intersection() {
            union() {
                linear_extrude(a_cen0) hook_layer_2d();
                translate([0, 0, a_cen0]) linear_extrude(t_center) center_2d();
                translate([0, 0, a_cen1]) linear_extrude(W - a_cen1) cheek_2d(r_e + fit + 0.1);
            }
            translate([-r_e - 1, -r_e - 1, -1]) cube([xf + r_e + 1, r_e + 1 + h, W + 2]);
        }
        translate([0, 0, a_hook1]) cylinder(r = r_slot, h = t_center + 2 * layer_gap);
        translate([0, 0, -1]) cylinder(d = pin_d + pin_grip, h = W + 2);
    }
}

// Cap body in chain A's link frame: chain A's top pin on the origin,
// chain B's top pin at [w, P/2].
module cap_body() {
    bridge_y0 = P / 2 + r_slot + 2;
    difference() {
        union() {
            link_lower(cap_top);
            translate([w, P / 2, 0]) mirror([1, 0, 0]) link_lower(cap_top - P / 2);
            translate([-r_e, bridge_y0, 0]) cube([w + 2 * r_e, cap_top - bridge_y0, W]);
            translate([w / 2 - tenon_w / 2, cap_top - eps, 0]) cube([tenon_w, tenon_h, W]);
        }
        translate([w / 2, cap_top + tenon_pin, -1]) cylinder(d = pin_d + pin_free, h = W + 2);
    }
}

cup_d      = max(50, min(90, globe_d * 0.5));
cup_base_r = sqrt(pow(tenon_w / 2, 2) + pow(W / 2, 2)) + 4;
cup_boss_h = tenon_h + 2;
cup_cone_h = max(0, cup_d / 2 - cup_base_r);   // 45 degree flare, prints without support
cup_rim_h  = 3;
cup_dish   = 4;                                // depth of the seat for the globe
cup_h      = cup_boss_h + cup_cone_h + cup_rim_h;

module cup() {
    difference() {
        union() {
            cylinder(r = cup_base_r, h = cup_boss_h);
            translate([0, 0, cup_boss_h - eps]) cylinder(r1 = cup_base_r, r2 = cup_d / 2, h = cup_cone_h + eps);
            translate([0, 0, cup_boss_h + cup_cone_h - eps]) cylinder(d = cup_d, h = cup_rim_h + eps);
        }
        translate([0, 0, cup_h - cup_dish + globe_d / 2]) sphere(d = globe_d, $fn = 120);
        // mortise for the cap's tenon
        translate([-tenon_w / 2 - 0.2, -W / 2 - 0.2, -1]) cube([tenon_w + 0.4, W + 0.4, tenon_h + 1.6]);
        // cross pin
        translate([0, -cup_d, tenon_pin]) rotate([-90, 0, 0]) cylinder(d = pin_d + pin_free, h = 2 * cup_d);
        // through hole for a screw, wire or cable tie to hold the globe
        translate([0, 0, -1]) cylinder(d = 4.5, h = cup_h + 2);
    }
}
