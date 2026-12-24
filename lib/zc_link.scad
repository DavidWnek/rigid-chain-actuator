// ---------------------------------------------------------------------------
//  Chain link.
//
//  One link is three fused layers along the pin axis:
//    hook layer   - carries the hooked finger, the socket for the opposite
//                   chain's finger, and a notch where that finger passes
//    centre layer - the body that the sprocket's teeth run past
//    roof layer   - plain, and thick; its lower end is the cheek that reaches
//                   over the next link's knuckle
//  The upper pin end is a knuckle the full height of the hook and centre
//  layers.  The sprocket drives it, and it grips the pin.  The lower pin end is
//  a single cheek in the roof layer, which turns on the next link's pin.  Flat
//  faces in front of the pins stop the chain bending toward the opposite
//  chain; it is free to bend the other way, round the sprocket.
//
//  The link prints flat, hook layer down, with no support.  For that every
//  layer has to rest on the one below or lean out from it at no more than 45
//  degrees.  So the knuckle stands on the bed rather than hanging at mid
//  height, and the underside of the roof and of the centre layer are cut back
//  at 45 degrees wherever there is nothing beneath them (see "corbel").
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

module cheek_raw_2d() {
    translate([-r_e, 0]) square([xf + r_e, P]);
    circle(r = r_e);
}

// Outline of the roof layer, with its cheek round the lower pin.  r_cut is the
// bite taken round the upper pin so the next link's cheek can turn there.  The
// hook layer uses the same outline turned end for end.
module cheek_2d(r_cut) {
    bend_max = 360 / N + 4;
    steps = 6;
    difference() {
        cheek_raw_2d();
        translate([0, P]) circle(r = r_cut);
        // trim the thin horn the bite would leave on the back edge
        polygon([[-r_e - 1, P + 1], [-r_e - 1, P - r_cut - 2.5], [-r_cut * 0.55, P - r_cut * 0.8], [0, P + 1]]);
        // room for the next link to bend back round the sprocket
        for (i = [1:steps])
            translate([0, P]) rotate(bend_max * i / steps)
                offset(delta = fit) cheek_raw_2d();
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

// Outline of the hook layer: the cheek outline turned end for end, so the
// knuckle (upper pin) stands on the bed and the bite is round the lower pin,
// where the next link's knuckle turns.
module hook_layer_2d() {
    difference() {
        translate([0, P]) mirror([0, 1]) cheek_2d(r_e + fit + 0.1);
        mate_sweep_2d();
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
        // room for the next link's knuckle, from the bed up to the cheek
        translate([0, 0, -1]) cylinder(r = r_slot, h = a_roof0 + 1);
        // pin holes: grips in the knuckle, turns in the cheek
        translate([0, P, -1]) cylinder(d = pin_d + pin_grip, h = W + 2);
        translate([0, 0, -1]) cylinder(d = pin_d + pin_free, h = W + 2);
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
pinp_r    = (pin_d + printed_pin_fit) / 2;
pinp_flat = pinp_r * (1 - cos(45));         // what the flat takes off the round
pinp_ch   = min(0.5, pinp_r / 3);
module pin_printed() {
    translate([0, 0, pinp_r - pinp_flat]) intersection() {
        rotate([0, 90, 0]) rotate_extrude($fn = 48)
            polygon([[0, 0], [pinp_r - pinp_ch, 0], [pinp_r, pinp_ch],
                     [pinp_r, pin_len - pinp_ch], [pinp_r - pinp_ch, pin_len], [0, pin_len]]);
        translate([-1, -pinp_r - 1, pinp_flat - pinp_r]) cube([pin_len + 2, 2 * pinp_r + 2, 2 * pinp_r]);
    }
}
