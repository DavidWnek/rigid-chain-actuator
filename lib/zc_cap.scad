// ---------------------------------------------------------------------------
//  Cap: ties the top link of each chain together and carries the top plate.
//
//  The cap body is the lower end of a link from each chain (fork, stop face,
//  and the socket for the last finger) fused into one block, so the top of
//  the column locks exactly as every joint below it does.  It prints flat,
//  hook layer down, like a link.  The top plate prints face down and pins onto
//  the cap's tenon with a spare chain pin.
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

// Round top plate: a disc with four mounting holes, on a boss that sockets
// over the cap's tenon.  Sized from the column unless top_plate_d is set.
top_boss_r = sqrt(pow(tenon_w / 2, 2) + pow(W / 2, 2)) + 4;
top_boss_h = tenon_h + 2;
top_d      = top_plate_d > 0 ? top_plate_d : ceil(2.2 * (w + 2 * r_e) / 5) * 5;
top_t      = max(4, round(top_d / 16));
top_bc     = top_d / 2 - max(7, 1.6 * top_hole_d);        // radius of the hole circle
top_fillet = max(0, min(5, top_bc - top_hole_d / 2 - 2 - top_boss_r));
top_h      = top_boss_h + top_t;                          // top of the cap body to the top face of the plate

// Modelled as printed: top face on the bed, boss up.
module top_plate() {
    zt = top_t + top_boss_h;
    difference() {
        union() {
            cylinder(d = top_d, h = top_t);
            translate([0, 0, top_t - eps]) cylinder(r1 = top_boss_r + top_fillet, r2 = top_boss_r, h = top_fillet + eps);
            cylinder(r = top_boss_r, h = zt);
        }
        // mortise for the cap's tenon
        translate([-tenon_w / 2 - 0.2, -W / 2 - 0.2, zt - tenon_h - 0.6]) cube([tenon_w + 0.4, W + 0.4, tenon_h + 2]);
        // cross pin, gripped by the boss
        translate([0, -top_d, zt - tenon_pin]) rotate([-90, 0, 0]) cylinder(d = pin_d + pin_grip, h = 2 * top_d);
        // four mounting holes
        for (a = [45:90:315]) rotate(a) translate([top_bc, 0, -1]) cylinder(d = top_hole_d, h = top_t + 2);
    }
}
