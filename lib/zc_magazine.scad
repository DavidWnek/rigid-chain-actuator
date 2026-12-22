// ---------------------------------------------------------------------------
//  Coiled magazine: a pair of plates per side with a spiral groove that the
//  pin ends follow, so the stored chain winds up beside the column instead of
//  running straight out.
//
//  The plate is an open frame (a ribbon along the groove, spokes, a foot)
//  rather than a solid sheet.  Each plate carries half-height spacers, so the
//  two plates of a magazine are mirror images and meet in the chain's mid
//  plane.  It keys into the end of a side plate with two dovetails.
//
//  Modelled like the side plates: outer face on the bed,
//    model x = global X,  model y = global Z (up),  model z = thickness.
// ---------------------------------------------------------------------------

mag_ribbon = groove_w + 2 * mag_wall;        // width of plate that carries the groove
mag_post_d = bolt_d + 8 * k;
mag_spoke  = 8 * k;
mag_hub_r  = max(mag_post_d / 2 + 1,
                 min(18 * k, sqrt(mag_rin * mag_rin - P * P / 4) - r_e - 1.5 * k));   // clear of the innermost links
mag_foot_t = min(45, mag_turn);              // the foot follows the outer turn this far round
mag_x0     = -plate_x - mag_gap;             // edge that butts against the side plate
mag_xl     = mag_pt(mag_foot_t)[0];          // left end of the foot

// dovetails that locate a magazine plate on the end of a side plate
dt_head  = min(13 * k, Ro - 4 * k);
dt_root  = dt_head * 0.6;
dt_depth = 7 * k;
dt_z     = [(floor_z - Rp - groove_w / 2) / 2,           // between the floor and the tail groove
            -Rp + r_e + 20 * k + dt_head / 2];           // above the spacer block
mag_ear_w = 14 * k;

// first time the spiral passes direction a (degrees, seen from the coil centre)
function mag_first_t(a) = let (t = (mag_phi0 - a) % 360) t < 0 ? t + 360 : t;
// furthest any part of the chain reaches in direction a
function mag_env(a) = max(mag_rin, mag_r(mag_first_t(a))) + Ro;
mag_post_a = [45, 135];
function mag_post_pos(a) = mag_C + (mag_env(a) + 2 * k + mag_post_d / 2) * [cos(a), sin(a)];

mag_screw_x = [lerp(mag_xl, mag_x0, 0.3), lerp(mag_xl, mag_x0, 0.7)];

module dovetail_2d(z, c = 0) {
    // points into the side plate (+X) from its edge; c = clearance all round
    x = -plate_x;
    polygon([[x - mag_gap - 1, z - dt_root / 2 + c], [x, z - dt_root / 2 + c],
             [x + dt_depth - c, z - dt_head / 2 + c], [x + dt_depth - c, z + dt_head / 2 - c],
             [x, z + dt_root / 2 - c], [x - mag_gap - 1, z + dt_root / 2 - c]]);
}
// what a side plate loses at each end so the magazines can key in
module dovetail_notches_2d() {
    for (m = [0, 1]) mirror([m, 0]) for (z = dt_z) dovetail_2d(z);
}

// a band of half width h along the whole track: straight entry, then the spiral
module mag_band_2d(h, over = 0) {
    n = max(2, ceil(mag_turn / 3));
    ts = [for (i = [0:n]) mag_turn * i / n];
    polygon(concat([for (t = ts) mag_pt(t, h)], [for (i = [n:-1:0]) mag_pt(ts[i], -h)]));
    translate(mag_pt(mag_turn)) circle(h);
    translate(mag_E) circle(h);
    translate([mag_E[0], -Rp - h]) square([mag_x0 + over - mag_E[0], 2 * h]);
}

// widened mouth where the groove crosses from side plate to magazine
module groove_mouth_2d(dir = 1) {
    gw = groove_w;
    x = dir > 0 ? -plate_x : mag_x0;
    polygon([[x - dir * eps, -Rp - gw / 2 - 0.6 * k], [x + dir * 5 * k, -Rp - gw / 2],
             [x + dir * 5 * k, -Rp + gw / 2], [x - dir * eps, -Rp + gw / 2 + 0.6 * k]]);
}

module mag_groove_2d() {
    mag_band_2d(groove_w / 2, over = 1);
    groove_mouth_2d(-1);
}

// the half-height spacers that hold the two plates apart
module mag_blocks_2d() {
    translate(mag_C) circle(r = mag_split ? mag_hub_r : mag_post_d / 2 + 2 * k);
    for (a = mag_post_a) translate(mag_post_pos(a)) circle(d = mag_post_d);
    translate([mag_xl, plate_z0]) square([mag_x0 - mag_xl, base_t]);
}

module mag_plate_2d() {
    mag_band_2d(mag_ribbon / 2);
    translate(mag_C) circle(mag_hub_r);
    // spokes: out to the outer turn, and on to the posts
    for (a = [0:45:315]) {
        t = mag_first_t(a);
        is_post = len(search(a, mag_post_a)) > 0;
        end = is_post ? mag_post_pos(a)
            : t <= mag_turn ? mag_pt(t) : mag_C;
        hull() { translate(mag_C) circle(d = mag_spoke); translate(end) circle(d = mag_spoke); }
    }
    for (a = mag_post_a) translate(mag_post_pos(a)) circle(d = mag_post_d);
    // foot: a strip that stands on the board, tied up to the track by webs
    translate([mag_xl, plate_z0]) square([mag_x0 - mag_xl, base_t + 2 * k]);
    nw = max(1, round((mag_x0 - mag_ear_w - mag_E[0]) / (40 * k)));
    for (i = [0:nw]) {
        x = lerp(mag_E[0], mag_x0 - mag_ear_w, i / nw);
        hull() { translate([x, plate_z0 + 4 * k]) circle(d = mag_spoke); translate([x, -Rp]) circle(d = mag_spoke); }
    }
    for (f = [0.5, 1]) hull() {
        translate([mag_pt(mag_foot_t * f)[0] + (f == 1 ? mag_spoke / 2 : 0), plate_z0 + 4 * k]) circle(d = mag_spoke);
        translate(mag_pt(mag_foot_t * f)) circle(d = mag_spoke);
    }
    // ear that runs up the end of the side plate, with the dovetails
    translate([mag_x0 - mag_ear_w, plate_z0]) square([mag_ear_w, dt_z[1] + dt_head / 2 + 4 * k - plate_z0]);
    for (z = dt_z) dovetail_2d(z, fit);
}
// A plate that is cut into tiles gets a solid band along each seam, because
// the open frame would otherwise leave the keys nothing to hold on to.
module mag_seam_bands_2d() {
    bw = sk_d + 4 * ks;
    intersection() {
        hull() mag_plate_2d();
        translate([mag_xmin - 1, plate_z0 - 1]) square([mag_x0 - mag_xmin + 1, mag_ztop - plate_z0 + 2]);   // not into the housing
        union() {
            for (i = [1:1:len(mag_xs) - 2]) translate([mag_xs[i] - bw, plate_z0 - 1]) square([2 * bw, mag_ztop - plate_z0 + 2]);
            for (j = [1:1:len(mag_zs) - 2]) translate([mag_xmin - 1, mag_zs[j] - bw]) square([mag_x0 - mag_xmin + 2, 2 * bw]);
        }
    }
}

module mag_plate() {
    hb = cavity / 2;
    difference() {
        union() {
            linear_extrude(plateT) { mag_plate_2d(); if (mag_split) mag_seam_bands_2d(); }
            translate([0, 0, plateT - eps]) linear_extrude(hb + eps) mag_blocks_2d();
        }
        translate([0, 0, plateT - groove_d]) linear_extrude(groove_d + hb + 1) mag_groove_2d();
        for (b = mag_bolts) translate([b[0], b[1], -1]) cylinder(d = bolt_d + 0.4, h = plateT + hb + 2);
        // screw-down holes through the foot, for fixing the magazine to the board
        for (x = mag_screw_x) translate([x, plate_z0 - 1, plateT + hb / 2]) hole_up(4.5, base_t + 2);
    }
}

// sx = 1: chain A's side (-X), sx = -1: chain B's.  front = the drive side (+Y).
module mag_placed(front, sx) {
    mirror([sx < 0 ? 1 : 0, 0, 0]) mirror([0, front ? 0 : 1, 0]) place_drive_plate() mag_plate();
}

// overall size of one plate on the bed, and how far the machine reaches
mag_pts = concat(
    [for (t = [0:5:mag_turn]) mag_pt(t, mag_ribbon / 2)],
    [for (a = mag_post_a) for (d = [[1, 1], [-1, -1]]) mag_post_pos(a) + mag_post_d / 2 * d],
    [[mag_x0 + dt_depth, plate_z0]]);
mag_size  = [max([for (p = mag_pts) p[0]]) - min([for (p = mag_pts) p[0]]),
             max([for (p = mag_pts) p[1]]) - min([for (p = mag_pts) p[1]])];
mag_xmin  = min([for (p = mag_pts) p[0]]);        // furthest the plate itself reaches
mag_ztop  = max([for (p = mag_pts) p[1]]);
mag_left  = min([for (a = [0:5:355]) mag_C[0] + mag_env(a) * cos(a)]);   // furthest the coiled chain reaches in X
mag_top   = max([for (a = [0:5:355]) mag_C[1] + mag_env(a) * sin(a)]);

// ---- a plate too big for the bed ------------------------------------------------
// Once it is cut, four bolts round the hub take the place of the one in its
// centre, so that tiles which meet there each get one.  The seams keep off
// every bolt, the dovetails to the housing, and the mouth of the track.
mag_keep   = bolt_d / 2 + sk_keep;
mag_hub_bc = 0.6 * mag_hub_r;                // the four hub bolts' circle
mag_hub4   = [for (a = [45:90:315]) mag_C + mag_hub_bc * [cos(a), sin(a)]];
mag_fixed  = concat([for (a = mag_post_a) mag_post_pos(a)],
                    [[mag_xl + 8 * k, plate_z0 + base_t / 2], [mag_x0 - 8 * k, plate_z0 + base_t / 2]]);
mag_xs     = cuts(mag_xmin, mag_x0 + dt_depth, seams(mag_xmin, mag_x0 + dt_depth, tile_lim_x,
                  concat([for (b = concat(mag_hub4, mag_fixed)) [b[0], mag_keep]], [for (x = mag_screw_x) [x, 2.25 + sk_keep]])));
mag_zs     = cuts(plate_z0, mag_ztop, seams(plate_z0, mag_ztop, tile_lim_y,
                  concat([for (b = concat(mag_hub4, mag_fixed)) [b[1], mag_keep]], [for (z = dt_z) [z, dt_head / 2 + sk_keep]],
                         [[-Rp, groove_w / 2 + sk_keep]])));
mag_tiles  = coil ? tile_count(mag_xs, mag_zs) : 1;
mag_split  = mag_tiles > 1;
// through bolts [X, Z]
mag_bolts  = concat(mag_split ? mag_hub4 : [mag_C], mag_fixed);

// does the globe, fully down, touch a coil?
function globe_gap() = let (g = [0, ext_min + cap_top + top_h + globe_d / 2])
    min(concat([for (a = [0:5:355]) norm(mag_C + mag_env(a) * [cos(a), sin(a)] - g)],
               [for (a = mag_post_a) norm(mag_post_pos(a) - g) - mag_post_d / 2])) - globe_d / 2;
