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

module sprocket_placed(sx, rot) {
    translate([sx * CA[0], Yi - 0.3, 0]) rotate([90, 0, 0]) rotate(rot) sprocket();
}
module sprockets(e) {
    sprocket_placed(1, psi_A(e));
    sprocket_placed(-1, tau_B(e) + key_rot());   // B is driven through the gears
}
module gears(e) {
    y = Yo + gear_gap + gear_w;
    translate([CA[0], y, 0]) rotate([90, 0, 0]) rotate(tau_A(e)) gear_shaft(key_rot());
    translate([-CA[0], y, 0]) rotate([90, 0, 0]) rotate(tau_B(e)) gear_shaft(key_rot());
    color("#d9534f") translate([motor_pos[0], y, motor_pos[1]]) rotate([90, 0, 0]) rotate(tau_P(e)) pinion();
}
module cap_placed(e) {
    place_link([-w / 2, e], [-w / 2, e + P]) cap_body();
    color("#c8c8c8") translate([0, W / 2, e + cap_top + tenon_pin]) rotate([90, 0, 0]) pin();
}
module cup_placed(e) {
    translate([0, 0, e + cap_top]) cup();
}

rails_per_side = coil ? 0 : max(0, ceil((links_per_chain * P - ext_min - wrap_len - tail_len) / rail_len));

module assembly(e) {
    chain_A(e); chain_B(e);
    color("#7d5ba6") cap_placed(e);
    color("#7d5ba6") cup_placed(e);
    if (show_globe)
        color("#ffffff", 0.35) translate([0, 0, e + cap_top + cup_h - cup_dish + globe_d / 2]) sphere(d = globe_d, $fn = 64);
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
    translate([motor_pos[0], Yo + cover_off + plate_t, motor_pos[1]]) rotate([-90, 0, 0]) nema17_dummy();
}

// moving parts only, close to the zip point
module zip_detail(e) {
    chain_A(e); chain_B(e);
    color("#8a8f98") sprockets(e);
}

// ---- fit check -------------------------------------------------------------
// Volume shared by parts that must never touch.  A clean design renders nothing.
check_what = "all";     // all | ab | aa | sprocket | cap | housing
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

// ---- hooks for the browser version (web/) -----------------------------------
// The page renders each part once, in place, and moves the copies itself, so
// it needs the parts one at a time and the numbers that place them.
web_name = "";
module web_part(name) {
    yg = Yo + gear_gap + gear_w;
    if (name == "link") link("A");
    else if (name == "cap") { cap_placed(0); cup_placed(0); }
    else if (name == "sprocket") sprocket_placed(1, 0);
    else if (name == "gear") translate([CA[0], yg, 0]) rotate([90, 0, 0]) gear_shaft(key_rot());
    else if (name == "pinion") translate([motor_pos[0], yg, motor_pos[1]]) rotate([90, 0, 0]) pinion();
    else if (name == "drive") place_drive_plate() plate_drive();
    else if (name == "plain") place_plain_plate() plate_plain();
    else if (name == "cover") place_cover() plate_cover();
    else if (name == "motor") translate([motor_pos[0], Yo + cover_off + plate_t, motor_pos[1]]) rotate([-90, 0, 0]) nema17_dummy();
    else if (name == "store_front") {
        if (coil) for (sx = [-1, 1]) mag_placed(true, sx);
        else for (i = [0:1:rails_per_side - 1]) for (sx = [-1, 1])
            translate([sx * (plate_x + i * rail_len), 0, plate_z0]) scale([sx, 1, 1]) rail();
    }
    else if (name == "store_back") { if (coil) for (sx = [-1, 1]) mag_placed(false, sx); }
}
module web_meta() {
    // lowest path position any pin can reach, then the pin path from 0 down to it in 1 mm steps
    s_lo = coil ? -wrap_len - tail_straight - (mag_rout * mag_rout - mag_rin * mag_rin) / (2 * mag_b)
                : ext_min - (links_per_chain + 2) * P;
    echo(str("ZC|dims|", [P, w, W, pin_d, pin_len, links_per_chain, ext_min, ext_max, Rp, N, wrap_len,
                          key_rot(), gear_T, pinion_teeth, motor_ang, CA[0], motor_pos[0], motor_pos[1],
                          coil ? 1 : 0, rails_per_side, globe_d, cap_top + cup_h - cup_dish, plate_z0,
                          coil ? mag_size[0] : 0, coil ? mag_size[1] : 0]));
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
    else if (part == "plate_sprocket") sprocket();
    else if (part == "plate_gear") gear_shaft(key_rot());
    else if (part == "plate_pinion") pinion();
    else if (part == "plate_side_drive") plate_drive();
    else if (part == "plate_side_plain") plate_plain();
    else if (part == "plate_cover") plate_cover();
    else if (part == "plate_cap") cap_body();
    else if (part == "plate_cup") cup();
    else if (part == "plate_magazine") mag_plate();
    else if (part == "plate_magazine_mirror") mirror([1, 0, 0]) mag_plate();
    else if (part == "plate_rail") rail();
    else if (part == "web") web_part(web_name);
    else if (part == "web_meta") web_meta();
    else if (part == "check_fit") check_fit(ext);
    else if (part == "slice_hook") slice_hook(ext);
}
