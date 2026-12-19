// ---------------------------------------------------------------------------
//  Chain link.
//
//  One link is three fused layers along the pin axis:
//    hook layer   - carries the hooked finger, the socket for the opposite
//                   chain's finger, and a notch where that finger passes
//    centre layer - the tongue knuckle (upper pin) that the sprocket drives
//    roof layer   - plain; closes the socket from above so the two chains
//                   cannot slide sideways off each other
//  The lower pin end is a fork (hook + roof layers) that takes the next
//  link's tongue.  Flat faces in front of the pins stop the chain bending
//  toward the opposite chain; it is free to bend the other way, round the
//  sprocket.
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

// Outline of the hook and roof layers.  r_cut is the bite taken round the
// upper pin so the next link's fork can turn there.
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
        circle(r = r_slot);                            // next link's tongue knuckle
        offset(delta = 0.5) tooth_in_link_2d();        // sprocket tooth
    }
}

module hook_layer_2d() {
    difference() {
        cheek_2d(r_e + fit + 0.1);
        mate_sweep_2d();
    }
}

// The link, hook layer on the bed (a = 0), lower pin on the origin.
module link(kind = "A") {
    difference() {
        union() {
            linear_extrude(a_cen0) hook_layer_2d();
            linear_extrude(t_hook - 0.05) finger_2d();
            translate([0, 0, a_cen0]) linear_extrude(t_center) center_2d();
            translate([0, 0, a_cen1]) linear_extrude(W - a_cen1) cheek_2d(r_e + fit + 0.1);
        }
        // fork slot
        translate([0, 0, a_hook1]) cylinder(r = r_slot, h = t_center + 2 * layer_gap);
        // pin holes: grips in the fork, turns in the tongue
        translate([0, 0, -1]) cylinder(d = pin_d + pin_grip, h = W + 2);
        translate([0, P, -1]) cylinder(d = pin_d + pin_free, h = W + 2);
        // id dimples on the roof face: one for A, two for B
        for (i = [0:(kind == "A" ? 0 : 1)])
            translate([xf - 3, P / 2 - 2 + 4 * i, W - 0.5]) cylinder(d = 2, h = 1);
    }
}

module link_A() { link("A"); }
module link_B() { mirror([1, 0, 0]) link("B"); }

module pin() { translate([0, 0, -pin_stick]) cylinder(d = pin_d, h = pin_len); }
