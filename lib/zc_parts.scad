// ---------------------------------------------------------------------------
//  Assembly, print plates and the fit check.
// ---------------------------------------------------------------------------

ext_mm = -1;            // set >= 0 from the command line to override "extend"
ext = ext_mm >= 0 ? ext_mm : ext_now;

// rotation of everything on the shafts for a given extension
function psi_A(e)  = on_arc(chain_s(e, links_per_chain));            // sprocket A seat angle
function tau_A(e)  = psi_A(e) - key_rot();                           // sync gear A tooth angle
function tau_B(e)  = 180 + 180 / gear_T - tau_A(e);                  // gear B, meshed with A
function tau_P(e)  = motor_ang + 180 + 180 / pinion_teeth
                     - (tau_A(e) - motor_ang) * gear_T / pinion_teeth;
// worm: puts a gap of the thread under whichever wheel tooth is at the bottom
function tau_W(e)  = worm_teeth * (tau_A(e) + wheel_tw / 2 + 90)
                     + 360 * (CA[0] - worm_xt - worm_z0) / wp;

module sprocket_placed(sx, rot) {
    translate([sx * CA[0], Yi - sp_boss_h - 0.3, 0]) rotate([90, 0, 0]) rotate(rot) sprocket();
}
module sprockets(e) {
    sprocket_placed(1, psi_A(e));
    sprocket_placed(-1, tau_B(e) + key_rot());   // B is driven through the gears
}
module gear_placed(sx, rot) {
    translate([sx * CA[0], Yo + gear_gap + gear_w, 0]) rotate([90, 0, 0]) rotate(rot) gear_shaft(key_rot());
}
module pinion_placed(rot) {
    translate([motor_pos[0], Yo + gear_gap + gear_w, motor_pos[1]]) rotate([90, 0, 0]) rotate(rot) pinion();
}
module gears(e) {
    gear_placed(1, tau_A(e));
    gear_placed(-1, tau_B(e));
    if (worm_drive) {
        color("#c9a227") wheel_placed(tau_A(e));
        color("#d9534f") worm_placed(tau_W(e));
        if (knob_on) color("#e8b84a") knob_placed(tau_W(e));
    } else color("#d9534f") pinion_placed(tau_P(e));
}
module cap_placed(e) {
    place_link([-w / 2, e], [-w / 2, e + P]) cap_body();
    color("#c8c8c8") translate([0, W / 2, e + cap_top + tenon_pin]) rotate([90, 0, 0]) pin();
}
module top_placed(e) {
    translate([0, 0, e + cap_top + top_h]) rotate([180, 0, 0]) top_plate();
}

rails_per_side = coil ? 0 : max(0, ceil((links_per_chain * P - ext_min - wrap_len - tail_len) / rail_len));

module assembly(e) {
    chain_A(e); chain_B(e);
    color("#7d5ba6") cap_placed(e);
    color("#7d5ba6") top_placed(e);
    if (show_globe)
        color("#ffffff", 0.35) translate([0, 0, e + cap_top + top_h + (sc_on ? sc_top_h : 0) + globe_d / 2]) sphere(d = globe_d, $fn = 64);
    color("#8a8f98") sprockets(e);
    color("#5b8c5a") gears(e);
    color("#d8d4cc") place_drive_plate() plate_drive();
    for (i = [0:1:rails_per_side - 1]) for (sx = [-1, 1])
        color("#b9b4aa") translate([sx * (plate_x + i * rail_len), 0, plate_z0]) scale([sx, 1, 1]) rail();
    if (coil) for (sx = [-1, 1]) {
        color("#b9b4aa") mag_placed(true, sx);
        if (!cutaway) color("#b9b4aa", 0.6) mag_placed(false, sx);
    }
    if (!cutaway) {
        color("#d8d4cc", 0.6) place_plain_plate() plate_plain();
    }
    color("#d8d4cc", cutaway ? 0.25 : 1) place_cover() plate_cover();
    if (worm_drive) color("#9aa7b4", cutaway ? 0.35 : 1) place_gearbox() gearbox();
    motor_placed();
    if (guide_on) color("#3fa7a0") guide_placed();
    if (enc_on) {
        color("#2f3640") enc_rest();
        if (!cutaway) color("#2f3640") enc_near();
    }
    if (sc_on) scissors(e);
}

// moving parts only, close to the zip point
module zip_detail(e) {
    chain_A(e); chain_B(e);
    color("#8a8f98") sprockets(e);
}

// ---- fit check -------------------------------------------------------------
// Volume shared by parts that must never touch.  A clean design renders nothing.
check_what = "all";     // all | ab | aa | sprocket | cap | housing | guide | coil | worm | scissor | enclosure
module housing_solid() { place_drive_plate() plate_drive(); place_plain_plate() plate_plain(); place_cover() plate_cover(); }
module gearbox_solid() { place_gearbox() gearbox(); motor_placed(false); }
module check_fit(e) {
    n = links_per_chain;
    if (check_what == "all" || check_what == "ab")
        for (i = [0:n - 1]) for (j = [max(0, i - 2):min(n - 1, i + 2)])
            intersection() { chain_A(e, i, i, false); chain_B(e, j, j, false); }
    if (check_what == "all" || check_what == "aa")
        for (i = [0:n - 2])
            intersection() { chain_A(e, i, i, false); chain_A(e, i + 1, i + 1, false); }
    if (check_what == "all" || check_what == "sprocket") {
        for (i = [0:n - 1]) intersection() { chain_A(e, i, i, false); sprocket_placed(1, psi_A(e)); }
        for (i = [0:n - 1]) intersection() { chain_B(e, i, i, false); sprocket_placed(-1, tau_B(e) + key_rot()); }
    }
    if (check_what == "all" || check_what == "cap") {
        intersection() { cap_placed(e); chain_A(e, 0, 1, false); }
        intersection() { cap_placed(e); chain_B(e, 0, 1, false); }
        intersection() { top_placed(e); union() { cap_placed(e); chain_A(e, 0, 0, true); chain_B(e, 0, 0, true); } }
    }
    if (check_what == "all" || check_what == "housing") {
        for (i = [0:n - 1]) {
            intersection() { chain_A(e, i, i, true); place_drive_plate() plate_drive(); }
            intersection() { chain_B(e, i, i, true); place_drive_plate() plate_drive(); }
            intersection() { chain_A(e, i, i, true); place_plain_plate() plate_plain(); }
            intersection() { chain_B(e, i, i, true); place_plain_plate() plate_plain(); }
        }
        intersection() { sprockets(e); place_drive_plate() plate_drive(); }
        intersection() { gears(e); union() { place_drive_plate() plate_drive(); place_cover() plate_cover(); place_plain_plate() plate_plain(); } }
        intersection() { gears(e); sprockets(e); }
    }
    // the column guide, pads pushed back as the chain holds them: against the column and the housing
    if ((check_what == "all" || check_what == "guide") && guide_on) {
        intersection() { guide_placed(); union() { chain_A(e); chain_B(e); cap_placed(e); top_placed(e); } }
        intersection() { guide_placed(); union() { housing_solid(); sprockets(e); gears(e); if (coil) for (sx = [-1, 1]) for (f = [true, false]) mag_placed(f, sx); } }
        if (enc_on) intersection() { guide_placed(); union() { enc_near(); enc_rest(); } }
    }
    // the stored chain: against its magazine, and turn against turn
    if ((check_what == "all" || check_what == "coil") && coil) {
        ss = chain_s(e, n);
        for (i = [0:n - 1]) if (ss[i + 1] < -wrap_len) {
            intersection() { chain_A(e, i, i, true); union() { mag_placed(true, 1); mag_placed(false, 1); } }
            for (j = [i + 2:1:n - 1]) if (norm(path_A(ss[i]) - path_A(ss[j])) < 2 * P + Ro)
                intersection() { chain_A(e, i, i, false); chain_A(e, j, j, false); }
        }
        intersection() { union() { mag_placed(true, 1); mag_placed(false, 1); }
                         union() { place_drive_plate() plate_drive(); place_plain_plate() plate_plain(); } }
    }
    // the worm gearbox: the mesh itself, and everything in and around the case
    if ((check_what == "all" || check_what == "worm") && worm_drive) {
        intersection() { worm_placed(tau_W(e)); wheel_placed(tau_A(e)); }
        intersection() { worm_placed(tau_W(e)); gearbox_solid(); }
        if (knob_on) {
            intersection() { knob_placed(tau_W(e)); union() { gearbox_solid(); housing_solid(); for (sx = [-1, 1]) for (f = [true, false]) mag_placed(f, sx); } }
            if (enc_on) intersection() { knob_placed(tau_W(e)); union() { enc_near(); enc_rest(); } }
        }
        intersection() { wheel_placed(tau_A(e)); union() { gearbox_solid(); housing_solid(); gear_placed(1, tau_A(e)); gear_placed(-1, tau_B(e)); } }
        intersection() { gearbox_solid(); union() { housing_solid(); gear_placed(1, tau_A(e)); gear_placed(-1, tau_B(e)); for (sx = [-1, 1]) mag_placed(true, sx); } }
        intersection() { place_gearbox() gearbox(); motor_placed(false); }
    }
    // the scissor stabiliser: against the machine, against the column, and against itself
    if ((check_what == "all" || check_what == "scissor") && sc_on) {
        intersection() {
            sc_base();
            union() {
                housing_solid(); gears(e); motor_placed(false); chain_A(e); chain_B(e); cap_placed(e); top_placed(e);
                if (worm_drive) place_gearbox() gearbox();
                if (guide_on) guide_placed();
                if (coil) for (sx = [-1, 1]) { mag_placed(true, sx); mag_placed(false, sx); }
                if (enc_on) { enc_near(); enc_rest(); }
            }
        }
        intersection() {
            sc_top(e);
            union() { sc_base(); chain_A(e); chain_B(e); cap_placed(e); top_placed(e); if (enc_on) { enc_near(); enc_rest(); } }
        }
        intersection() { sc_stacks(e); union() { sc_base(); sc_top(e); top_placed(e); if (enc_on) { enc_near(); enc_rest(); } } }
        // arms that share a layer, stage against stage
        for (which = [1, 2], k = [0:1:sc_n - 2])
            intersection() { sc_stack(e, which, k); sc_stack(e, which, k + 1); }
        // one side's arms against the next side's
        for (i = [0, 1], j = [2, 3])
            intersection() { sc_side_at(i) translate([0, 0, sc_side_z(i)]) sc_stack(e); sc_side_at(j) translate([0, 0, sc_side_z(j)]) sc_stack(e); }
    }
    // the enclosure against everything it covers, and against the column
    if ((check_what == "all" || check_what == "enclosure") && enc_on) {
        intersection() {
            union() { enc_near(); enc_rest(); }
            union() {
                chain_A(e); chain_B(e); cap_placed(e); top_placed(e);
                housing_solid(); gears(e); motor_placed(false);
                if (worm_drive) place_gearbox() gearbox();
                for (sx = [-1, 1]) { mag_placed(true, sx); mag_placed(false, sx); }
            }
        }
        // panels against their own clips, apart from the slots
        intersection() { enc_panel("roof"); union() { enc_panel("near"); enc_panel("far"); enc_panel("left"); enc_panel("right"); } }
    }
}

// 2D slice through the hook layer (development aid)
module slice_hook(e) {
    y = W / 2 - t_hook / 2;
    projection(cut = true) translate([0, 0, y]) rotate([-90, 0, 0]) {
        chain_A(e, pins = false); chain_B(e, pins = false);
    }
}

// ---- print plates ----------------------------------------------------------
link_dx = r_e + Ro + 4;              // footprint of one link on the bed
link_dy = r_e + P + r_b + 3;
module links_plate(kind) {
    nx = max(1, floor(bed_x / link_dx));
    ny = max(1, floor(bed_y / link_dy));
    count = min(links_per_chain, nx * ny);
    echo(str("this plate holds ", count, " of the ", links_per_chain, " ", kind, " links (bed fits ", nx * ny, ")"));
    for (i = [0:count - 1])
        translate([(i % nx) * link_dx, floor(i / nx) * link_dy, 0])
            { if (kind == "A") link_A(); else translate([Ro - r_e, 0, 0]) link_B(); }
}

// Every pin the design needs and a few spare, in a block as near square as the bed allows.
pins_spare = 4;
pin_dx     = pin_len + 3;
pin_dy     = 2 * pinp_r + 3;
pins_nx    = max(1, floor((bed_x + 3) / pin_dx));
pins_ny    = max(1, floor((bed_y + 3) / pin_dy));
pins_count = min(pins_needed + pins_spare, pins_nx * pins_ny);
pins_cols  = min(pins_nx, max(ceil(pins_count / pins_ny), round(sqrt(pins_count * pin_dy / pin_dx))));
module pins_plate() {
    echo(pins_count >= pins_needed
        ? str("this plate holds ", pins_count, " pins: the ", pins_needed, " needed and ", pins_count - pins_needed, " spare")
        : str("this plate holds ", pins_count, " of the ", pins_needed, " pins needed (bed fits ", pins_nx * pins_ny, ")"));
    for (i = [0:pins_count - 1])
        translate([(i % pins_cols) * pin_dx, floor(i / pins_cols) * pin_dy, 0]) pin_printed();
}

// ---- hooks for the browser version (web/) -----------------------------------
// The page renders each part once, in place, and moves the copies itself, so
// it needs the parts one at a time and the numbers that place them.
web_name = "";
module web_part(name) {
    if (name == "link") link("A");
    else if (name == "cap") { cap_placed(0); top_placed(0); }
    else if (name == "sprocket") sprocket_placed(1, 0);
    else if (name == "gear") gear_placed(1, 0);
    else if (name == "pinion") pinion_placed(0);
    else if (name == "worm") worm_placed(0);
    else if (name == "knob") { if (knob_on) knob_placed(0); }
    else if (name == "wheel") wheel_placed(0);
    else if (name == "gearbox") place_gearbox() gearbox();
    else if (name == "drive") place_drive_plate() plate_drive();
    else if (name == "plain") place_plain_plate() plate_plain();
    else if (name == "cover") place_cover() plate_cover();
    else if (name == "motor") motor_placed();
    else if (name == "guide") { if (guide_on) guide_placed(); }
    else if (name == "store_front") {
        if (coil) for (sx = [-1, 1]) mag_placed(true, sx);
        else for (i = [0:1:rails_per_side - 1]) for (sx = [-1, 1])
            translate([sx * (plate_x + i * rail_len), 0, plate_z0]) scale([sx, 1, 1]) rail();
    }
    else if (name == "store_back") { if (coil) for (sx = [-1, 1]) mag_placed(false, sx); }
    else if (name == "sc_base") { if (sc_on) sc_base(); }
    else if (name == "sc_top") { if (sc_on) sc_top(0); }
    // one arm, lying along X in the plane of a side, its inner face on y = 0
    else if (name == "sc_arm") { if (sc_on) sc_arm_at(0, 0, 0, 0); }
    else if (name == "enc_near") { if (enc_on) enc_near(); }
    else if (name == "enc_rest") { if (enc_on) enc_rest(); }
}
module web_meta() {
    // lowest path position any pin can reach, then the pin path from 0 down to it in 1 mm steps
    s_lo = coil ? -wrap_len - tail_straight - (mag_rout * mag_rout - mag_rin * mag_rin) / (2 * mag_b)
                : ext_min - (links_per_chain + 2) * P;
    echo(str("ZC|dims|", [P, w, W, pin_d, pin_len, links_per_chain, ext_min, ext_max, Rp, N, wrap_len,
                          key_rot(), gear_T, pinion_teeth, motor_ang, CA[0], motor_pos[0], motor_pos[1],
                          coil ? 1 : 0, rails_per_side, globe_d, cap_top + top_h, plate_z0,
                          coil ? mag_size[0] : 0, coil ? mag_size[1] : 0,
                          // 25: the worm drive
                          worm_drive ? 1 : 0, worm_teeth, tau_W(0) - worm_teeth * tau_A(0), Yw, -worm_a,
                          // 30: the enclosure, and what to export for it
                          enc_on ? 1 : 0, 2 * enc_gs[0] * enc_gs[1], 2 * enc_ge[0] * enc_ge[1],
                          len(enc_join_lens), len(enc_corner_lens), enc_n_foot, len(enc_roof_plain) > 0 ? enc_roof_plain[0] : -1, len(enc_roof_plain),
                          // 38: things to look at: the coil's centre, and the box
                          coil ? mag_C[0] : 0, coil ? mag_C[1] : 0, coil ? mag_rout + Ro : 0,
                          enc_on ? enc_XO : 0, enc_on ? enc_YB : 0, enc_on ? enc_YF : 0, enc_on ? enc_top : 0,
                          // 45: printed pins: how many the design needs, and how many are on the plate
                          pins_needed, pins_count,
                          // 47: the thumb knob on the worm
                          knob_on ? 1 : 0,
                          // 48: the column guide
                          guide_on ? 1 : 0,
                          // 49: the scissor stabiliser: on, stages, arm length, stage height with the column down,
                          // fixed pin along a rail, the two layers, the pin lines of the X and Y rails, the frame's
                          // centre along Y, the platform above the top plate, arms, half width of the frame
                          sc_on ? 1 : 0, sc_n, sc_L, sc_h0, sc_sf, sc_o1, sc_o2, sc_zx, sc_zy, sc_y0, sc_top_h, sc_arms, sc_o2 + sc_t]));
    echo(str("ZC|slots|", enc_on ? enc_roof_slots : []));
    echo(str("ZC|path|", [for (s = [0:-1:s_lo]) path_A(s)]));
}

module zc_main() {
    zc_report();
    if (part == "assembly") assembly(ext);
    else if (part == "zip_detail") zip_detail(ext);
    else if (part == "link_pair") { link_A(); translate([w + 14, 0, 0]) link_B(); }
    else if (part == "plate_link_A") link_A();
    else if (part == "plate_link_B") link_B();
    else if (part == "plate_links_A") links_plate("A");
    else if (part == "plate_links_B") links_plate("B");
    else if (part == "plate_pin") pin_printed();
    else if (part == "plate_pins") pins_plate();
    else if (part == "plate_sprocket") sprocket();
    else if (part == "plate_gear") gear_shaft(key_rot());
    else if (part == "plate_pinion") pinion();
    else if (part == "plate_worm") worm();
    else if (part == "plate_worm_wheel") worm_wheel();
    else if (part == "plate_knob") knob();
    else if (part == "plate_guide") guide();
    else if (part == "plate_gearbox") gearbox();
    else if (part == "plate_side_drive") plate_drive();
    else if (part == "plate_side_plain") plate_plain();
    else if (part == "plate_cover") plate_cover();
    else if (part == "plate_cap") cap_body();
    else if (part == "plate_top") top_plate();
    else if (part == "plate_magazine") mag_plate();
    else if (part == "plate_magazine_mirror") mirror([1, 0, 0]) mag_plate();
    else if (part == "plate_rail") rail();
    else if (part == "plate_enc_side") enc_flat(enc_ts);
    else if (part == "plate_enc_end") enc_flat(enc_te);
    else if (part == "plate_enc_roof") enc_roof_tile(min(enc_tile, enc_roof_n - 1));
    else if (part == "plate_enc_corners") enc_strip_plate(enc_corner_lens, true);
    else if (part == "plate_enc_joins") enc_strip_plate(enc_join_lens, false);
    else if (part == "plate_enc_feet") enc_feet_plate();
    else if (part == "plate_sc_arm") sc_arm();
    else if (part == "plate_sc_arms") sc_arms_plate();
    else if (part == "plate_sc_rail") sc_rail();
    else if (part == "plate_sc_leg") sc_leg();
    else if (part == "plate_sc_block") sc_block();
    else if (part == "plate_sc_foot") sc_foot();
    else if (part == "plate_sc_bridge") sc_bridge();
    else if (part == "plate_sc_spacers") sc_spacers_plate();
    else if (part == "web") web_part(web_name);
    else if (part == "web_meta") web_meta();
    else if (part == "check_fit") check_fit(ext);
    else if (part == "slice_hook") slice_hook(ext);
}
