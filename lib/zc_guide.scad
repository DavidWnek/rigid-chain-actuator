// ---------------------------------------------------------------------------
//  Column guide: an optional block that rests on top of the housing and
//  steadies the column where it leaves it.
//
//  Two tongues hang down into the open pockets between the side plates, one
//  each side of the column.  Each tongue is a pair of leaves with a raised
//  land that is wider than the gap between the plates, so the leaves spring
//  in and grip: the guide pushes in by hand and stays put without screws.
//
//  Above the housing a rub pad bears on the back of each chain.  A pad stands
//  on the middle of a thin leaf that is held at both ends, and is drawn
//  guide_preload nearer the column than the chain's back, so the leaf is
//  always bent a little and the two pads squeeze the column between them.
//  The back of a chain is flat for most of each link with a notch at every
//  joint; the pad is long enough to bridge the notch and has a lead-in at
//  both ends.
//
//  Modelled first as it sits: x = global X, y = global Y, z = 0 on top of the
//  housing.  It prints upside down, top face on the bed, tongues upwards.
// ---------------------------------------------------------------------------

guide_on  = column_guide;
gd_h      = 16;                              // height above the housing
gd_lift   = 1;                               // the springs stop this far short of the housing's top
gd_back   = w / 2 + r_e;                     // back of a chain
gd_pad_t  = 2.5;
gd_pad_w  = W - 2;                           // across the chain
gd_pad_c  = 1.5;                             // lead-in at each end of a pad
gd_stem   = 1.5;                             // pad to leaf
gd_stem_w = 4;
gd_room   = guide_preload + 1.2;             // air behind a leaf; the housing lets the column move 0.5
gd_wy     = pin_len / 2 + 1;                 // half width of the opening: the pin ends pass through it
gd_by     = max(Yo, gd_wy + 2.5);            // half width of the block
gd_face   = gd_back - guide_preload;         // a pad's face before the chain pushes it back
gd_leaf   = gd_face + gd_pad_t + gd_stem;    // front of a leaf
gd_solid  = gd_leaf + guide_spring_t + gd_room;      // the block is solid from here outwards
// tongues
gd_tx0    = blk_x0 + blk_w + 0.3;            // beside the housing's own column guide block
gd_tl     = max(8, min(20, plate_x - 14 - gd_tx0 - 1));
gd_td     = max(8, min(15, guide_h - R_tip - 8));    // how far they reach down
gd_tt     = 2;                               // leaf of a tongue
gd_ty     = Yi - 0.15;                       // its outer face
gd_bump   = guide_grip + 0.15;               // the land stands this proud, so it is guide_grip wider than the gap
gd_xe     = gd_tx0 + gd_tl + 3;              // half length of the block

module gd_tongue_leaf_2d(sprung = false) {   // [y, z], for the leaf on the +Y side
    z1 = -gd_td * 0.5;  z2 = z1 - 4;  g = sprung ? 0.1 : gd_bump;
    polygon([[gd_ty - gd_tt, eps], [gd_ty, eps], [gd_ty, z1 + g], [gd_ty + g, z1], [gd_ty + g, z2],
             [gd_ty, z2 - g], [gd_ty, -gd_td + 1], [gd_ty - 0.8, -gd_td], [gd_ty - gd_tt, -gd_td]]);
}

// One pad on its stem.  back moves it away from the column, as the chain does.
module gd_pad(back = 0) {
    xf = gd_face + back;  c = gd_pad_c;
    rotate([90, 0, 0]) linear_extrude(gd_pad_w, center = true)
        polygon([[xf + c, gd_lift], [xf, gd_lift + c], [xf, gd_h - c], [xf + c, gd_h],
                 [xf + gd_pad_t, gd_h], [xf + gd_pad_t, gd_lift]]);
    translate([xf + gd_pad_t - eps, -gd_stem_w / 2, gd_lift]) cube([gd_stem + 2 * eps, gd_stem_w, gd_h - gd_lift]);
}

// As it sits on the housing.  sprung draws the pads pushed back flush with the chain
// and the tongues squeezed in between the plates.
module guide_placed_body(sprung = false) {
    back = sprung ? guide_preload + 0.05 : 0;
    difference() {
        linear_extrude(gd_h) difference() {
            rounded_rect_2d(-gd_xe, -gd_by, gd_xe, gd_by, 2);
            // the opening for the column, which also frees both springs
            translate([-gd_solid, -gd_wy]) square([2 * gd_solid, 2 * gd_wy]);
            // through holes between the leaves of each tongue
            for (sx = [-1, 1]) translate([sx > 0 ? gd_tx0 : -gd_tx0 - gd_tl, -(gd_ty - gd_tt)])
                square([gd_tl, 2 * (gd_ty - gd_tt)]);
        }
    }
    for (m = [0, 1]) mirror([m, 0, 0]) {
        // spring leaf, held at both ends
        translate([gd_leaf, -gd_wy - eps, gd_lift]) cube([guide_spring_t, 2 * gd_wy + 2 * eps, gd_h - gd_lift]);
        gd_pad(back);
        // tongue
        for (my = [0, 1]) mirror([0, my, 0])
            translate([gd_tx0, 0, 0]) rotate([90, 0, 90]) linear_extrude(gd_tl) gd_tongue_leaf_2d(sprung);
    }
}

// As printed: top face on the bed.
module guide() { translate([0, 0, gd_h]) rotate([180, 0, 0]) guide_placed_body(false); }
// (a hair above the housing, so that the two faces it rests on do not count as touching in the fit check)
module guide_placed(sprung = true) { translate([0, 0, guide_h + 0.02]) guide_placed_body(sprung); }
