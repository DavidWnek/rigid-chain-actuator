// ---------------------------------------------------------------------------
//  Derived dimensions shared by every module.
//
//  Link frame (2D):  x = toward the opposite chain,  y = along the chain.
//  Lower pin D at [0,0], upper pin U at [0,pitch].  The mating plane between
//  the two chains is x = xc.  The third axis "a" is the pin axis, a = 0 on the
//  print bed, hook layer first.
// ---------------------------------------------------------------------------

P   = pitch;
w   = chain_gap;
xc  = w / 2;                       // mating plane
face_gap = 0.1;                    // total daylight left between the two chains' front faces
xf  = xc - face_gap / 2;           // a link's own front face

r_b = knuckle_r;                   // knuckle (sprocket roller) radius
r_e = knuckle_r;                   // radius of the cheek round the lower pin
r_slot = r_b + fit + 0.1;          // cavity the neighbour's knuckle turns in

// layer stack along the pin axis
a_hook0 = 0;
a_hook1 = t_hook;
a_cen0  = t_hook + layer_gap;
a_cen1  = a_cen0 + t_center;
a_roof0 = a_cen1 + layer_gap;
W       = a_roof0 + t_roof;        // overall link width
a_mid   = (a_cen0 + a_cen1) / 2;   // plane the sprocket runs in
pin_len = W + 2 * pin_stick;
pins_needed = 2 * links_per_chain + 3;   // one per link, two in the cap, one through the top plate

// sprocket
N   = sprocket_teeth;
Rp  = P / (2 * sin(180 / N));      // pitch radius
sag = Rp * (1 - cos(180 / N));     // how far the pitch circle bulges past a link's pin line
r_seat    = r_b + seat_clear;
tooth_add = 1.0;                   // tooth tip above the pitch circle
R_tip     = Rp + tooth_add;
x_cb      = sag + tooth_add + 0.7; // centre layer keeps in front of this so teeth can enter

// hooked finger: an arc about the link's own upper pin U, so it swings
// straight into the opposite chain as the link straightens.
Ri  = sqrt(pow(xc + lip_t, 2) + pow(P / 2, 2));  // inner (pulling) face
Ro  = Ri + hook_t;                                // outer (pushing) face
Rm  = (Ri + Ro) / 2;
phi_tip  = asin((-P / 2 + hook_rise) / Rm);       // finger tip, seen from U
phi_root = -acos(max(0, xf - 3) / Ro);            // buried start of the finger
phi_join = asin((-P / 2) / Rm);                   // where it crosses the mate's joint line
hook_swing = phi_tip - phi_join + asin((hook_t / 2 + 1) / Rm); // link angle at which the tip is clear

// a link coming off the sprocket is tilted by 180/N when its upper pin reaches the column
tilt_at_entry = 180 / N;

// the drive
CD      = w + 2 * Rp;                         // centre distance of the two sprocket shafts
gear_T  = max(12, round(CD / gear_module));   // sync gear teeth
gear_m  = CD / gear_T;                        // actual module
pin_PD  = gear_m * pinion_teeth;
reduction = drive == "worm" ? worm_teeth : gear_T / pinion_teeth;
travel_per_motor_rev = N * P / reduction;

// shafts (printed, one piece with each sync gear)
key_d     = 11.5;                             // D key diameter
key_flat  = 1.8;                              // depth of its flat
shaft_d   = 12.4;                             // journal through the front plate
shaft_end = 8;                                // journal in the back plate and in the cover
spl_n     = 6;                                // teeth on the spline that drives sync gear A from the worm wheel
spl_fit   = 0.2;                              // air all round it in its socket

// housing
side_clear = 0.5;                             // link side to plate face
groove_w   = pin_d + 0.5;
groove_d   = pin_stick + 0.6;
finger_reach = Ro;                            // worst case reach of a hook from its own pin line
guide_h    = guide_pitches * P;               // housing top above the sprocket tangent line
floor_z    = -Rp - finger_reach - 3;          // lowest thing a chain needs
base_t     = 10;
plate_x    = w / 2 + 2 * Rp + tail_len;       // half width of the side plates
plate_z0   = floor_z - base_t;
plate_z1   = guide_h;
gear_gap   = 1.0;                             // air each side of the gears
cover_off  = gear_w + 2 * gear_gap;           // front plate face to cover face

// travel.  ext is the height of chain A's top pin above the sprocket line.
wrap_len  = Rp * 90 * PI / 180;
ext_min0  = guide_h + 0.5 * P;                                // lowest the housing allows (an enclosure raises it, see zc_enclosure)
ext_max   = (links_per_chain - 1) * P - wrap_len - 0.5 * P;   // leaves the last link on the sprocket side

// stored chain.  "coil" winds each tail into a flat spiral beside the column;
// "straight" lets it run out along rails.  A chain bends only one way (the way
// it wraps its sprocket), so the spiral turns the same way and the chain is
// fed in from the outside.
coil       = storage == "coil";
tail_store = links_per_chain * P - ext_min0 - wrap_len + P;   // chain to put away past each sprocket, one pitch spare
mag_clear  = 2;                     // air between the coiled chain and the housing
mag_gap    = 0.3;                   // butt joint between a magazine plate and a side plate
mag_wall   = 4;                     // plate left each side of the groove
mag_rin    = 1.2 * Rp;              // tightest turn of the pin path
mag_pitch  = Ro + r_e + P * P / (8 * (mag_rin + Ro + r_e)) + 1.5;   // radial spacing of the turns
mag_b      = mag_pitch / (2 * PI);  // radius lost per radian of turn
// The straight run before the spiral has to be long enough for the coil to
// clear the housing, and the coil gets smaller as the straight run takes more
// of the chain, so settle the two against each other.
function mag_rout_for(ts) = sqrt(mag_rin * mag_rin + 2 * mag_b * max(P, tail_store - ts));
function mag_lead(ro)     = atan(mag_b / ro);
function mag_reach_x(ro)  = let (te = (ro - mag_rin) / mag_b * 180 / PI, p0 = -90 + mag_lead(ro))
    max([for (t = [0:3:te]) (ro - mag_b * t * PI / 180) * cos(p0 - t)]);
function mag_tail_for(ts, n = 12) = n == 0 ? ts
  : let (ro = mag_rout_for(ts))
    mag_tail_for(Rp + tail_len + mag_clear + Ro + mag_reach_x(ro) - ro * sin(mag_lead(ro)), n - 1);
tail_straight = coil ? mag_tail_for(Rp + tail_len) : 1e9;   // sprocket to the start of the spiral
mag_rout  = mag_rout_for(tail_straight);                     // pin path radius where the chain enters
mag_phi0  = -90 + mag_lead(mag_rout);                        // entry point seen from the coil centre
mag_turn  = (mag_rout - mag_rin) / mag_b * 180 / PI;         // degrees of spiral
mag_E     = [-(w / 2 + Rp) - tail_straight, -Rp];            // where the spiral starts (X, Z)
mag_C     = mag_E - mag_rout * [cos(mag_phi0), sin(mag_phi0)];   // coil centre

function lerp(a, b, t) = a + (b - a) * t;

// A round hole that prints lying on its side.  Above the middle the wall
// leans in at 45 degrees instead of closing over as an arch, and stops at a
// flat narrow enough to bridge (never lower than the top of the circle).
// The roof points along +Y; "turn" swings it.
module teardrop_2d(d, turn = 0, flat = 2) {
    r = d / 2;
    f = min(flat / 2, r * (sqrt(2) - 1));
    circle(d = d);
    rotate(turn) polygon([[-r * cos(45), r * sin(45)], [r * cos(45), r * sin(45)],
                          [f, r * sqrt(2) - f], [-f, r * sqrt(2) - f]]);
}

// extension at which a full set of links sits round the sprockets (used by tools/check_fit.py)
check_base = guide_h + 1.3 * P;

function r1(v) = round(v * 10) / 10;
function r2(v) = round(v * 100) / 100;
function g_of(mm3) = round(mm3 * 1.24 / 1000 / 10) * 10;      // grams of PLA, to the nearest 10
module zc_report() {
    m3 = worm_drive ? 8 : 4;
    echo(str("pitch=", P, " check_base=", check_base, " ext_min=", ext_min, " coil=", coil ? 1 : 0, " worm=", worm_drive ? 1 : 0, " knob=", knob_on ? 1 : 0, " guide=", guide_on ? 1 : 0, " scissor=", sc_on ? 1 : 0, " ext_max=", ext_max, " enc=", enc_on ? 1 : 0,
             " roof_tiles=", enc_on ? enc_roof_n : 0, " joins=", enc_on ? len(enc_join_lens) : 0, " "));
    echo(str("=== ZIP CHAIN ACTUATOR ==="));
    echo(str("travel: ", round(travel), " mm   (column top from ", round(ext_min), " to ", round(ext_max), " mm above the sprocket line)"));
    echo(str("links: ", links_per_chain, " x link A + ", links_per_chain, " x link B (mirror image)"));
    echo(str("pins: ", pins_needed, " x ", pin_d, " mm dia x ", pin_len, " mm long (dowel pins or cut rod, or print plate_pins: ", r2(2 * pinp_r), " mm dia", snap_on ? str(", ", r2(2 * (pinp_r + snap_h)), " mm across the snap ridge") : "", ")"));
    echo(str("bolts: 6 x M", bolt_d, " x ", ceil((3 * plate_t + cover_off + W + 2 * side_clear + 4) / 5) * 5, " + ", coil ? 13 : 3, " x M", bolt_d, " x ", ceil((2 * plate_t + W + 2 * side_clear + 4) / 5) * 5, ", with nuts.  Motor: 4 x M3 x 8",
             worm_drive ? ".  Gearbox: 4 x M3 x 12" : ""));
    echo(str("column: about ", w + 2 * r_e, " x ", W, " mm in section"));
    echo(str("top plate: ", top_d, " mm across, ", top_t, " mm thick, four ", top_hole_d, " mm holes on a ", r1(2 * top_bc), " mm circle"));
    if (coil) {
        echo(str("storage: coiled, ", round(mag_turn / 36) / 10, " turns each side.  Print 2 x plate_magazine + 2 x plate_magazine_mirror, each ",
                 ceil(mag_size[0]), " x ", ceil(mag_size[1]), " mm"));
        echo(str("footprint: ", ceil(enc_on ? 2 * enc_XO + 2 * enc_cw : -2 * mag_left), " mm wide; the coils reach ", ceil(mag_top), " mm above the sprocket line"));
    } else {
        echo(str("storage: straight, ", rails_per_side, " rails per side x ", rail_len, " mm (stored chain runs ", round(links_per_chain * P - ext_min - wrap_len), " mm out from each sprocket)"));
        echo(str("footprint: ", ceil(2 * (plate_x + rails_per_side * rail_len)), " mm wide"));
    }
    echo(str("sprocket: ", N, " teeth, pitch radius ", r1(Rp), " mm; shafts ", r1(CD), " mm apart"));
    if (worm_drive) {
        echo(str("gears: 2 x ", gear_T, "T sync gears, module ", r2(gear_m), "; worm and ", worm_teeth, "T wheel, reduction ", worm_teeth, ":1"));
        echo(str("worm: ", r1(worm_od), " mm across, ", r1(worm_len), " mm long, lead angle ", r1(worm_gam), " deg, so it holds the column with the motor off"));
    } else
        echo(str("gears: 2 x ", gear_T, "T + pinion ", pinion_teeth, "T, module ", r2(gear_m), ", reduction ", r2(reduction), ":1"));
    echo(str("drive: one motor turn lifts ", r1(travel_per_motor_rev), " mm; full travel is ", r1(travel / travel_per_motor_rev), " turns"));
    echo(str("hook: needs ", r1(hook_swing), " deg of link swing; links enter at ", r1(tilt_at_entry), " deg"));
    if (sc_on) {
        echo(str("scissors: ", sc_n, " stages a side of ", r1(sc_L), " mm arms, standing ", r1(sc_amin), " to ", r1(sc_amax), " deg; frame ", r1(2 * sc_o0), " mm square on ", round(sc_leg_l), " mm legs",
                 sc_y0 > 0 ? str(", centred ", r1(sc_y0), " mm off the column towards the motor") : ""));
        echo(str("scissor parts: ", sc_arms, " x arm, 8 x rail (", r1(2 * sc_xc), " mm), 4 x leg, 4 x block, 4 x foot, 2 x bridge (", r1(2 * sc_o0), " mm), 8 x spacer"));
        echo(str("scissor screws, all M3: ", 4 * (3 * sc_n - 2), " x 16 with lock nuts (arm to arm); 4 x 25 and 4 x 30 with washers and lock nuts (sliding ends); 4 x 30 and 4 x 35 (fixed ends); 32 x 25 (rails to posts); 4 x 10 (bridges to rails); 8 x 10 (feet); and 4 x M4 x 25 with nuts (bridges to the top plate)"));
        echo(str("platform: the top frame is ", r1(sc_top_h), " mm above the top plate, from ", round(sc_zp0 + sc_top_h - plate_z0), " to ", round(sc_zp0 + sc_top_h - plate_z0 + travel), " mm above the board; a thread in the top of each corner, on a ", r1(2 * (sc_xc - sc_post / 2)), " mm square"));
    }
    if (enc_on) {
        echo(str("enclosure: ", ceil(2 * enc_XO + 2 * enc_cw), " x ", ceil(enc_YF - enc_YB + 2 * enc_cw), " x ", ceil(enc_top + enc_cw - enc_z0), " mm outside, panels ", enc_t, " mm thick, about ", g_of(enc_volume), " g of plastic"));
        echo(str("enclosure panels: 2 x front/back ", r1(enc_LX), " x ", r1(enc_LZ), " mm; 2 x end ", r1(enc_LY), " x ", r1(enc_LZ), " mm; roof ", r1(enc_LX), " x ", r1(enc_LY),
                 " mm with a ", r1(enc_slot[2] - enc_slot[0]), " x ", r1(enc_slot[3] - enc_slot[1]), " mm slot centred ", r1(enc_LX / 2), " mm along and ", r1((enc_slot[1] + enc_slot[3]) / 2), " mm in from the edge on the plain plate's side"));
        echo(str("enclosure tiles: ", 2 * enc_gs[0] * enc_gs[1], " x plate_enc_side (", r1(enc_ts[0]), " x ", r1(enc_ts[1]), "), ",
                 2 * enc_ge[0] * enc_ge[1], " x plate_enc_end (", r1(enc_te[0]), " x ", r1(enc_te[1]), "), ",
                 enc_roof_n, " x plate_enc_roof (", r1(enc_tr[0]), " x ", r1(enc_tr[1]), "): enc_tile ", enc_roof_slots, " has the slot",
                 len(enc_roof_plain) > 0 ? str(", the other ", len(enc_roof_plain), " are plain") : ""));
        echo(str("enclosure strips: ", len(enc_corner_lens), " corner strips (plate_enc_corners) and ", len(enc_join_lens), " joining strips (plate_enc_joins), printed standing up; ", enc_n_foot, " foot clips (plate_enc_feet)"));
    } else if (enclosure)
        echo("enclosure: left out, it needs coiled storage");
    if (hook_swing > tilt_at_entry - 2)
        echo("WARNING: hook is too long for this sprocket. Lower hook_rise or hook_t, or use fewer sprocket teeth.");
    if (plate_t < groove_d + 1.5)
        echo("WARNING: plate_t is too thin for the pin grooves. Raise plate_t or lower pin_stick.");
    if (xf - x_cb < 4)
        echo("WARNING: centre layer is thin. Raise chain_gap.");
    if (cheek_t < 3)
        echo(str("WARNING: the cheek round the lower pin is only ", r1(cheek_t), " mm thick at the pin, because its underside is cut back at 45 degrees to print without support. Raise t_roof to ", ceil(pin_reach + 4 - layer_gap), " or more."));
    if (snap_on && !snap_fits)
        echo(str("WARNING: the middle of the pin (", r1(snap_z), " mm up the link) is not inside the knuckle, which has room for the pin's groove only from ", r1(snap_floor), " to ", r1(snap_ceil), " mm. Change t_hook, t_center or t_roof so that half the link's width falls in the centre layer, or set pin_ridge to 0."));
    if (eye_wall < 1)
        echo(str("WARNING: the bottom cheek has only ", r1(eye_wall), " mm of plastic round the pin. Raise knuckle_r or lower pin_d."));
    if (knuckle_full < 3)
        echo(str("WARNING: only the top ", r1(max(0, knuckle_full)), " mm of each knuckle is a full round for the sprocket to drive, because the knuckle is cut back underneath to print over the next link's bottom cheek. Raise t_center or t_hook, or lower knuckle_r."));
    if (w - Ro * cos(phi_tip) < r_e * 0.6)
        echo("WARNING: hook reaches the opposite pin. Raise chain_gap or lower hook_rise / hook_t / lip_t.");
    if (coil && (min(mag_size) > min(bed_x, bed_y) || max(mag_size) > max(bed_x, bed_y)))
        echo(str("WARNING: a magazine plate (", ceil(mag_size[0]), " x ", ceil(mag_size[1]), " mm) is bigger than the bed (", bed_x, " x ", bed_y, " mm). If your printer is larger, set bed_x and bed_y. Otherwise use fewer links, a longer tail_len, or straight storage."));
    if (coil && show_globe && globe_gap() < 3)
        echo("WARNING: the globe touches the coiled chain when the column is down. Raise guide_pitches or use a smaller globe.");
    if (top_bc - top_hole_d / 2 < top_boss_r + 2)
        echo("WARNING: the top plate is too small for its mounting holes. Raise top_plate_d or lower top_hole_d.");
    if (worm_drive && gb_low < plate_z0 + 0.5)
        echo("WARNING: the worm gearbox hangs below the base. Use fewer worm_teeth or more sprocket_teeth.");
    if (worm_drive && worm_a - nema_screw - mkey_d / 2 < gb_stub_d / 2)
        echo("WARNING: the stub under the worm wheel stands in front of two of the access holes for the motor screws. Use more worm_teeth, or reach those two screws at an angle.");
    if (worm_drive && worm_gam > 9)
        echo("WARNING: the worm's lead angle is steep enough that the load may drive it backwards. Lower gear_module.");
    if (sc_on && (sc_leg_l + sc_post) / sqrt(2) > scissor_bed)
        echo(str("WARNING: the scissor frame's legs (", round(sc_leg_l), " mm) do not fit a ", scissor_bed, " mm bed even corner to corner. Print them on a larger printer."));
    if (sc_on && sc_amax > 62)
        echo("WARNING: the scissor arms stand steeper than 62 degrees with the column up. Lower scissor_max_angle or use longer arms.");
    if (sc_on && sc_s1 + 4 > sc_xc - sc_post)
        echo("WARNING: the scissor arms are too long for their rails. Lower scissor_arm or set it to 0.");
    if (sc_on && sc_y0 - (sc_xc - sc_post) > sc_ynear - 2)
        echo("WARNING: the scissor frame is too small to stand over the machine. Raise scissor_bed.");
    if (travel <= 0)
        echo("WARNING: not enough links for any travel.");
}
