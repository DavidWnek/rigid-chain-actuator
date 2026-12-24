// ---------------------------------------------------------------------------
//  Chain link.
//
//  One link is three fused layers along the pin axis:
//    hook layer   - carries the hooked finger, the socket for the opposite
//                   chain's finger, and a notch where that finger passes
//    centre layer - the body that the sprocket's teeth run past
//    roof layer   - plain, and thick; its lower end is the top cheek, which
//                   reaches over the next link's knuckle
//  The joint is a fork and a tongue, closed on both sides.  The upper pin end
//  is the tongue: a knuckle that the sprocket drives and that grips the pin.
//  The lower pin end is the fork: a bottom cheek in the hook layer and a top
//  cheek in the roof layer, with the next link's knuckle between them.  The
//  pin passes through cheek, knuckle and cheek, so one link cannot slide off
//  the next along the pin, whatever the pin's fit.  Flat faces in front of
//  the pins stop the chain bending toward the opposite chain; it is free to
//  bend the other way, round the sprocket.
//
//  The link prints flat, hook layer down, with no support.  For that every
//  layer has to rest on the one below or lean out from it at no more than 45
//  degrees.  The knuckle cannot simply hang at mid height over the next
//  link's bottom cheek, so it grows out of the wall round that cheek at 45
//  degrees (see "knuckle_corbel"), and the cheek is a low cone that fits
//  under it.  The underside of the roof and of the centre layer are cut back
//  the same way wherever there is nothing beneath them (see "corbel").
//
//  Chain B uses the mirror image of this link.
// ---------------------------------------------------------------------------

function arc_pts(r, a0, a1, n) =
    [for (i = [0:n]) let (a = a0 + (a1 - a0) * i / n) [r * cos(a), r * sin(a)]];

// slice of a ring about the origin, optionally with a rounded far end
module ring_sector(r0, r1, a0, a1, round_end = false) {
    n = max(8, ceil(abs(a1 - a0) / 2));
    polygon(concat(arc_pts(r1, a0, a1, n), arc_pts(r0, a1, a0, n)));
    if (round_end) rotate(a1) translate([(r0 + r1) / 2, 0]) circle(d = r1 - r0);
}

// The finger: an arc about this link's own upper pin.
//   grow - radial clearance, back/fwd - extra sweep in degrees at root/tip
module finger_2d(grow = 0, back = 0, fwd = 0) {
    translate([0, P])
        ring_sector(Ri - grow, Ro + grow, phi_root - back, phi_tip + fwd, round_end = true);
}

// Pose of a chain A link whose upper pin is at path position s:
// [lower pin position, lean toward +X in degrees]
function link_pose(s) =
    let (U = path_A(s), D = path_A(prev_s(s)))
    [D, atan2(U[0] - D[0], U[1] - D[1])];

// Everything the opposite chain's fingers sweep through, seen from this link,
// as both chains travel from fully unzipped to fully zipped.  Cutting this out
// of the hook layer makes the socket (finger of the opposite link half a pitch
// lower) and the notch (finger root of the one half a pitch higher), with the
// right shape for links that are still turning when the fingers go in.
sweep_steps = 48;
module mate_sweep_2d() {
    // closing (grow then shrink) smooths the scallops left between samples
    offset(r = -0.5) offset(r = 0.5)
    for (d = [-1.5, -0.5, 0.5, 1.5]) for (k = [0:sweep_steps]) {
        s  = -1.2 * P + 2.9 * P * k / sweep_steps;   // this link's upper pin
        me = link_pose(s);
        it = link_pose(s + d * P);                   // opposite link (drawn as chain A, then mirrored)
        rotate(me[1]) translate(-me[0]) mirror([1, 0])
            translate(it[0]) rotate(-it[1]) finger_2d(grow = fit, fwd = 1.5);
    }
}

// One sprocket tooth, placed where it sits when this link is on the sprocket.
module tooth_in_link_2d() {
    intersection() {
        translate([-Rp * cos(180 / N), P / 2]) circle(r = R_tip);
        circle(r = P - r_seat);
        translate([0, P]) circle(r = P - r_seat);
    }
}

bend_max = 360 / N + 4;            // how far one link turns on the next, and a little to spare

// The bottom cheek ends in a small nose round the pin, not the full round of
// the top cheek: the next link's knuckle hangs over it, and the closer the
// wall it hangs from is to the pin, the lower the knuckle can start.
eye_r   = min(pin_d / 2 + 1.6, r_b - fit - 0.4);
bite_r  = eye_r + fit + 0.1;       // that wall: the bite round the upper pin, in the hook layer
eye_wall = eye_r - (pin_d + pin_free) / 2;    // plastic round the pin in the bottom cheek
r_horn  = r_e + fit + 0.1;

module cheek_raw_2d(nose = r_e) {
    translate([-r_e, 0]) square([xf + r_e, P]);
    circle(r = nose);
}

// Outline of a layer that has a cheek: round the lower pin a nose of the
// given radius, round the upper pin a bite of radius r_cut so that the next
// link's cheek can turn there.
module cheek_2d(r_cut, nose = r_e) {
    steps = 6;
    difference() {
        cheek_raw_2d(nose);
        translate([0, P]) circle(r = r_cut);
        // trim the thin horn the bite would leave on the back edge
        polygon([[-r_e - 1, P + 1], [-r_e - 1, P - r_horn - 2.5], [-r_horn * 0.55, P - r_horn * 0.8], [0, P + 1]]);
        // room for the next link to bend back round the sprocket
        for (i = [1:steps])
            translate([0, P]) rotate(bend_max * i / steps)
                offset(delta = fit) cheek_raw_2d(nose);
    }
}

module center_2d() {
    difference() {
        union() {
            translate([x_cb, 0]) square([xf - x_cb, P]);
            translate([0, P]) circle(r = r_b);
            // neck from the knuckle to the body; kept below the joint line
            intersection() {
                hull() {
                    translate([0, P]) circle(r = r_b);
                    translate([x_cb, P - r_b]) square([1.5, r_b]);
                }
                translate([0, P - 2 * r_b]) square([xf, 2 * r_b]);
            }
        }
        circle(r = r_slot);                            // next link's knuckle
        offset(delta = 0.5) tooth_in_link_2d();        // sprocket tooth
    }
}

// Outline of the hook layer: the bottom cheek round the lower pin, and a bite
// round the upper pin where the next link's bottom cheek turns.
module hook_layer_2d() {
    difference() {
        cheek_2d(bite_r, eye_r);
        mate_sweep_2d();
    }
}

// The knuckle hangs over the next link's bottom cheek, so it has to grow out
// of something that stands on the bed.  That is the wall of the bite: the arc
// of radius bite_r about the upper pin, from where the bent neighbour stops
// cutting into it (knuckle_a0) round to the joint line in front of the pin.
// This is everything that can be printed on that arc: at each height the wall
// has moved in toward the pin by as much, and beyond the two ends of the arc
// it spreads from the end points.  Drawn about the pin, bed at z = 0.
//   a0, a1 - ends of the arc, degrees      drop - lowers the whole surface
knuckle_a0 = 180 + bend_max + 12;
module knuckle_corbel(a0, a1 = 360, drop = 0) {
    h  = a_cen1 + 2;
    ro = r_slot + 2;
    translate([0, 0, -drop]) {
        rotate(a0) rotate_extrude(angle = a1 - a0, $fn = 96)
            polygon([[bite_r, 0], [ro, 0], [ro, h], [0, h], [0, bite_r]]);
        for (a = [a0, a1]) rotate(a) translate([bite_r, 0, 0]) cylinder(r1 = 0, r2 = h, h = h, $fn = 48);
    }
}
// where the knuckle is a full round again: the height of its underside at
// the point of the rim farthest from both ends of the arc
knuckle_low  = sqrt(r_b * r_b + bite_r * bite_r + 2 * r_b * bite_r * cos((360 - knuckle_a0) / 2));
knuckle_full = a_cen1 - knuckle_low;          // height of full round left for the sprocket

// The knuckle: a full round at the top, where the sprocket drives it, cut
// back underneath to what prints.
module knuckle() {
    translate([0, P, 0]) intersection() {
        cylinder(r = r_b, h = a_cen1);
        knuckle_corbel(knuckle_a0);
    }
}

// Room for the next link's knuckle at this link's lower pin: the slot it
// turns in between the two cheeks, and below that the space its underside
// sweeps through as the chain bends, which leaves the bottom cheek as a low
// cone under it.
module knuckle_room() {
    translate([0, 0, a_hook1]) cylinder(r = r_slot, h = a_roof0 - a_hook1);
    intersection() {
        translate([0, 0, -1]) cylinder(r = r_slot, h = a_hook1 + 2);
        knuckle_corbel(knuckle_a0 - bend_max, 362, layer_gap * sqrt(2));
    }
}

// Everything that can be printed on top of a flat shape without support: the
// shape itself, spreading outwards at 45 degrees as it rises.  A layer that is
// cut to this has a sloping underside wherever it overhangs the one below.
// corbel() takes any shape and is slow; corbel_convex() is quick.
module corbel(h) {
    minkowski() {
        linear_extrude(eps) children();
        cylinder(r1 = eps, r2 = h, h = h, $fn = 16);
    }
}
module corbel_convex(h) {
    hull() {
        linear_extrude(eps) children();
        translate([0, 0, h]) linear_extrude(eps) offset(r = h, $fn = 32) children();
    }
}

// The cut under the centre layer follows the sockets, takes several seconds
// and cannot be seen from outside, so only the print plates get it.  Parts
// drawn in place keep the full layer, which is the same shape with nothing cut
// off: whatever clears it also clears the printed link.
function is_plate(p) = len(p) > 6 && [for (i = [0:5]) p[i]] == ["p", "l", "a", "t", "e", "_"];
link_exact = is_plate(part);

roof_h    = W - a_cen1;                       // roof layer, with the gap below it
// what the centre layer stands on
module center_seat_2d() { intersection() { hook_layer_2d(); offset(delta = 1) center_2d(); } }
// What the roof stands on: the body of the centre layer, as rectangles that
// keep clear of the slot for the next link's knuckle.
roof_y0   = x_cb < r_slot ? sqrt(r_slot * r_slot - x_cb * x_cb) : 0;
module roof_seat_2d(i) {
    if (i == 0) translate([x_cb, roof_y0]) square([xf - x_cb, P - roof_y0]);
    else if (roof_y0 > 0) translate([r_slot, 0]) square([xf - r_slot, roof_y0]);
}

// The cheek hangs out over the next link's knuckle from the body in front of
// it, so it is a wedge: thinnest behind the pin.  pin_reach is how far the pin
// is from the nearest thing the cheek can stand on, which is how much of the
// roof's thickness is lost at the pin.
pin_reach = max(x_cb, r_slot);
cheek_t   = roof_h - pin_reach;               // what is left of the cheek at the pin
// The knuckle carries a cone that fills the space under the wedge, whichever
// way the links are turned.  It lengthens the grip on the pin and takes up the
// play between one link and the next along the pin.
cone_r    = pin_reach - layer_gap;            // radius at which the cone would come down to the knuckle's face
cone_top  = pin_d / 2 + 1.2;

// The three layers and the finger, without holes.
module link_layers(finger = true) {
    linear_extrude(a_cen0) hook_layer_2d();
    if (finger) linear_extrude(t_hook - 0.05) finger_2d();
    translate([0, 0, a_cen0]) intersection() {
        linear_extrude(t_center) center_2d();
        if (link_exact) corbel(t_center) center_seat_2d();
    }
    knuckle();
    translate([0, P, a_cen1 - eps]) intersection() {
        cylinder(r1 = cone_r, r2 = cone_top, h = max(eps, cone_r - cone_top));
        cylinder(r = r_b, h = roof_h);
    }
    translate([0, 0, a_cen1]) intersection() {
        linear_extrude(roof_h) intersection() {
            cheek_2d(r_e + fit + 0.1);
            // stop short of the feather edge where the wedge runs out
            offset(r = roof_h - 0.8) for (i = [0, 1]) roof_seat_2d(i);
        }
        for (i = [0, 1]) corbel_convex(roof_h) roof_seat_2d(i);
    }
}

// The link, hook layer on the bed (a = 0), lower pin on the origin.
module link(kind = "A") {
    difference() {
        link_layers();
        knuckle_room();
        // pin holes: grips in the knuckle, turns in the two cheeks
        translate([0, P, -1]) cylinder(d = pin_d + pin_grip, h = W + 2);
        translate([0, 0, -1]) cylinder(d = pin_d + pin_free, h = W + 2);
        if (snap_on) translate([0, P, snap_z]) snap_groove();
        // id dimples on the roof face: one for A, two for B
        for (i = [0:(kind == "A" ? 0 : 1)])
            translate([xf - 3, P / 2 - 2 + 4 * i, W - 0.5]) cylinder(d = 2, h = 1);
    }
}

module link_A() { link("A"); }
module link_B() { mirror([1, 0, 0]) link("B"); }

module pin() { translate([0, 0, -pin_stick]) cylinder(d = pin_d, h = pin_len); }

// A pin to print instead of buying dowel pins, modelled as printed.  It lies
// on the bed so the layers run along it (a pin printed standing up snaps
// between layers), on a flat cut where the round would lean out past 45
// degrees.  Both ends are chamfered to start in the holes and run in the grooves.
//
// A printed hole comes out smaller than drawn and a printed pin a little
// fatter, so the pin is drawn thinner than the hole (printed_pin_percent) and
// slides in.  What holds it is the snap: a low ridge on each side of the pin
// at mid length, and a groove round the inside of the knuckle's hole at mid
// width of the link.  The pin clicks in with the same length showing at both
// ends.  The ridge is wider than the holes it has to pass through on the way,
// so a slot through the middle of the pin lets its two sides spring together.
pinp_r    = pin_d * printed_pin_percent / 200;
pinp_flat = pinp_r * (1 - cos(45));         // what the flat takes off the round
pinp_ch   = min(0.5, pinp_r / 3);

snap_on    = pin_ridge > 0;
snap_h     = pin_ridge;
snap_crest = 0.8;                           // length of the ridge's flat top
snap_ramp  = snap_h / tan(30);              // each end is a 30 degree ramp, so it pushes in and out by hand
snap_len   = snap_crest + 2 * snap_ramp;
snap_lo    = 25;                            // the ridge starts this far below the pin's widest line, in degrees,
snap_hi    = 35;                            // and stops this far above it
snap_z     = W / 2;                         // the middle of the pin is at mid width of the link
snap_hole_r   = (pin_d + pin_grip) / 2;
snap_groove_r = max(snap_hole_r, pinp_r) + snap_h + 0.15;
snap_groove_g = snap_groove_r - snap_hole_r;        // depth of the groove
snap_groove_m = snap_len + 0.4;                     // length of its mouth, at the wall of the hole: the ridge and 0.2 mm each way
// The slot is long, so that the two sides bend easily and far less than would
// mark them, and it ends inside the cheeks, well clear of both planes where a
// cheek meets the knuckle.
snap_slot_w   = max(0.8, 2 * pinp_r / 3);
snap_slot_l   = max(snap_len + 2, min(11 * pinp_r, W - 7.5));
// the knuckle has plastic all round the groove between these heights
snap_floor = sqrt(pow(snap_groove_r, 2) + bite_r * bite_r + 2 * snap_groove_r * bite_r * cos((360 - knuckle_a0) / 2)) + 0.6;
snap_ceil  = a_cen1 + cone_r - max(cone_top, snap_groove_r + 0.8);
snap_fits  = snap_z - snap_groove_m / 2 >= snap_floor && snap_z + snap_groove_m / 2 <= snap_ceil;

// The groove, about the pin's axis and centred on z = 0.  Its two ends slope
// at 45 degrees, so the upper one prints without support.
module snap_groove() {
    m  = snap_groove_m / 2;
    r0 = snap_hole_r - 0.02;
    g  = snap_groove_r - r0;
    rotate_extrude($fn = 48)
        polygon([[0, -m], [r0, -m], [snap_groove_r, -m + g], [snap_groove_r, m - g], [r0, m], [0, m]]);
}

// The ridge, about the pin's axis (along X) at mid length.  It is only on the
// two sides of the pin as it lies on the bed, where the slot lets it give, and
// its underside rises at 45 degrees from the pin so that it prints.
module pin_snap_ridge() {
    R  = pinp_r + snap_h;
    y0 = pinp_r * cos(snap_lo);
    z0 = -pinp_r * sin(snap_lo);
    zt = pinp_r * sin(snap_hi);
    translate([pin_len / 2, 0, 0]) intersection() {
        rotate([0, 90, 0]) rotate_extrude($fn = 64)
            polygon([[0, -snap_len / 2], [pinp_r, -snap_len / 2], [R, -snap_crest / 2],
                     [R, snap_crest / 2], [pinp_r, snap_len / 2], [0, snap_len / 2]]);
        rotate([90, 0, 90]) linear_extrude(snap_len + 1, center = true)
            for (s = [-1, 1]) scale([s, 1])
                polygon([[0, z0], [y0, z0], [y0 + zt - z0, zt], [0, zt]]);
    }
}

module pin_snap_slot() {
    translate([pin_len / 2, 0, -pinp_r - 1]) hull()
        for (s = [-1, 1]) translate([s * (snap_slot_l - snap_slot_w) / 2, 0, 0])
            cylinder(d = snap_slot_w, h = 2 * pinp_r + 2, $fn = 24);
}

module pin_printed() {
    translate([0, 0, pinp_r - pinp_flat]) intersection() {
        difference() {
            union() {
                rotate([0, 90, 0]) rotate_extrude($fn = 48)
                    polygon([[0, 0], [pinp_r - pinp_ch, 0], [pinp_r, pinp_ch],
                             [pinp_r, pin_len - pinp_ch], [pinp_r - pinp_ch, pin_len], [0, pin_len]]);
                if (snap_on) pin_snap_ridge();
            }
            if (snap_on) pin_snap_slot();
        }
        translate([-1, -pinp_r - 2, pinp_flat - pinp_r]) cube([pin_len + 2, 2 * pinp_r + 4, 2 * pinp_r]);
    }
}
