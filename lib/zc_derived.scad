// ---------------------------------------------------------------------------
//  Derived dimensions shared by every module.
//
//  Link frame (2D):  x = toward the opposite chain,  y = along the chain.
//  Lower pin D at [0,0], upper pin U at [0,pitch].  The mating plane between
//  the two chains is x = xc.  The third axis "a" is the pin axis, a = 0 on the
//  print bed, hook layer first.
// ---------------------------------------------------------------------------

// "size" enlarges the machine.  Every length that shapes a part is multiplied
// by k.  What you buy or tune stays as it is: pins, bearings, screws, the
// motor, and the clearances in the Fits section.
k   = size;
ks  = sqrt(k);                     // for walls that need not grow as fast as the machine

tH       = t_hook * k;             // the three layers of a link
tC       = t_center * k;
tR       = t_roof * k;
fin_t    = hook_t * k;             // the hooked finger
lip      = lip_t * k;
fin_rise = hook_rise * k;
gearW    = gear_w * k;
plateT   = plate_t * k;
tailL    = tail_len * k;
// Bearings on the pin ends, which roll in the tracks where a bare pin would
// slide: [bore, outside, width].  They fix the pin's diameter.
function roller_spec(n0) = let (n = str(n0)) n == "MR63" ? [3, 6, 2.5] : n == "623" ? [3, 10, 4] : n == "625" ? [5, 16, 5]
                        : n == "688" ? [8, 16, 5] : n == "608" ? [8, 22, 7] : undef;
rb        = roller_spec(pin_bearing);
roller    = !is_undef(rb);
roller_od = roller ? rb[1] : 0;
roller_w  = roller ? rb[2] : 0;
roller_keep = 2;                   // pin left beyond a bearing, for a push-on retaining washer or a drop of threadlocker
pinD      = roller ? rb[0] : pin_d;
stick     = roller ? roller_w + roller_keep : pin_stick * k;

P   = pitch * k;
w   = chain_gap * k;
xc  = w / 2;                       // mating plane
face_gap = 0.1;                    // total daylight left between the two chains' front faces
xf  = xc - face_gap / 2;           // a link's own front face

r_b = knuckle_r * k;               // knuckle (sprocket roller) radius
r_e = knuckle_r * k;               // radius of the cheek round the lower pin
r_slot = r_b + fit + 0.1;          // cavity the neighbour's knuckle turns in

// layer stack along the pin axis
a_hook0 = 0;
a_hook1 = tH;
a_cen0  = tH + layer_gap;
a_cen1  = a_cen0 + tC;
a_roof0 = a_cen1 + layer_gap;
W       = a_roof0 + tR;        // overall link width
a_mid   = (a_cen0 + a_cen1) / 2;   // plane the sprocket runs in
pin_len = W + 2 * stick;

// sprocket
N   = sprocket_teeth;
Rp  = P / (2 * sin(180 / N));      // pitch radius
sag = Rp * (1 - cos(180 / N));     // how far the pitch circle bulges past a link's pin line
r_seat    = r_b + seat_clear * k;  // the polygon effect it absorbs grows with the sprocket
tooth_add = 1.0 * k;               // tooth tip above the pitch circle
R_tip     = Rp + tooth_add;
x_cb      = sag + tooth_add + 0.7 * k; // centre layer keeps in front of this so teeth can enter

// hooked finger: an arc about the link's own upper pin U, so it swings
// straight into the opposite chain as the link straightens.
Ri  = sqrt(pow(xc + lip, 2) + pow(P / 2, 2));  // inner (pulling) face
Ro  = Ri + fin_t;                                // outer (pushing) face
Rm  = (Ri + Ro) / 2;
phi_tip  = asin((-P / 2 + fin_rise) / Rm);       // finger tip, seen from U
phi_root = -acos(max(0, xf - 3 * k) / Ro);        // buried start of the finger
phi_join = asin((-P / 2) / Rm);                   // where it crosses the mate's joint line
hook_swing = phi_tip - phi_join + asin((fin_t / 2 + k) / Rm); // link angle at which the tip is clear

// a link coming off the sprocket is tilted by 180/N when its upper pin reaches the column
tilt_at_entry = 180 / N;

// the drive
CD      = w + 2 * Rp;                         // centre distance of the two sprocket shafts
gear_T  = max(12, round(CD / (gear_module * k)));   // sync gear teeth
gear_m  = CD / gear_T;                        // actual module
pin_PD  = gear_m * pinion_teeth;
reduction = drive == "worm" ? worm_teeth : gear_T / pinion_teeth;
travel_per_motor_rev = N * P / reduction;

// Bearings and axles.  Everything on a sprocket's axis turns on 608 "skateboard"
// bearings (8 x 22 x 7 mm) round a fixed 8 mm steel axle, as a skateboard wheel
// does: the bearings sit in pockets in the printed parts, and printed tubes on
// the axle hold their inner rings apart, so the nuts on the axle can be done up
// tight.  The load goes through steel and the bearings; plastic only has to
// carry the torque, and it does that at a large radius.
sb_id     = 8;                                // 608: bore
sb_od     = 22;                               //      outside
sb_w      = 7;                                //      width
sb_pocket = sb_od + bearing_fit;              // pocket a bearing pushes into
sb_seat   = sb_od - 2.6;                      // hole behind a pocket: the ledge it leaves touches only the outer ring
axle_d    = sb_id;
axle_hole = axle_d + 0.3;
tube_od   = 11;                               // spacer tube: bears on a bearing's inner ring (12 mm) and nothing else
tube_id   = axle_d + 0.4;
ring_h    = 1.0;                              // raised ring on a plate that does the same
bore_d    = tube_od + 1;                      // hole through the printed shafts, clear of the tube

// shafts (printed, one piece with each sync gear)
key_d     = max(11.5 * k, bore_d + 7);        // D key diameter
key_flat  = min(1.8 * k, key_d / 2 - bore_d / 2 - 1.6);   // depth of its flat
shaft_d   = key_d + 0.9;                      // round part, through the drive-side plate

// housing
side_clear = 0.5;                             // link side to plate face
groove_w   = (roller ? roller_od : pinD) + 0.5;
groove_d   = stick + 0.6;
finger_reach = Ro;                            // worst case reach of a hook from its own pin line
guide_h    = guide_pitches * P;               // housing top above the sprocket tangent line
floor_z    = -Rp - finger_reach - 3 * k;      // lowest thing a chain needs
base_t     = 10 * k;
plate_x    = w / 2 + 2 * Rp + tailL;       // half width of the side plates
plate_z0   = floor_z - base_t;
plate_z1   = guide_h;
gear_gap   = 1.0;                             // air each side of the gears
cover_off  = gearW + 2 * gear_gap;           // front plate face to cover face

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
mag_clear  = 2 * k;                 // air between the coiled chain and the housing
mag_gap    = 0.3;                   // butt joint between a magazine plate and a side plate
mag_wall   = 4 * k;                 // plate left each side of the groove
mag_rin    = 1.2 * Rp;              // tightest turn of the pin path
mag_pitch  = Ro + r_e + P * P / (8 * (mag_rin + Ro + r_e)) + 1.5 * k;   // radial spacing of the turns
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
    mag_tail_for(Rp + tailL + mag_clear + Ro + mag_reach_x(ro) - ro * sin(mag_lead(ro)), n - 1);
tail_straight = coil ? mag_tail_for(Rp + tailL) : 1e9;   // sprocket to the start of the spiral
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
    n608 = (worm_drive ? 6 : 4) + (catch_on ? 2 : 0);
    echo(str("pitch=", P, " check_base=", check_base, " ext_min=", ext_min, " coil=", coil ? 1 : 0, " worm=", worm_drive ? 1 : 0, " enc=", enc_on ? 1 : 0,
             " roof_tiles=", enc_on ? enc_roof_n : 0, " joins=", enc_on ? len(enc_join_lens) : 0,
             " side_tiles=", side_tiles, " cover_tiles=", cover_tiles, " mag_tiles=", mag_tiles, " catch=", catch_on ? 1 : 0, " "));
    echo(str("=== ZIP CHAIN ACTUATOR ==="));
    echo(str("travel: ", round(travel), " mm   (column top from ", round(ext_min), " to ", round(ext_max), " mm above the sprocket line)"));
    echo(str("links: ", links_per_chain, " x link A + ", links_per_chain, " x link B (mirror image)"));
    echo(str("pins: ", 2 * links_per_chain + 3, " x ", pinD, " mm dia x ", pin_len, " mm long"));
    if (roller)
        echo(str("pin bearings: ", 4 * links_per_chain + 4, " x ", pin_bearing, " (", rb[0], " x ", rb[1], " x ", rb[2], " mm), one on each end of every chain pin, held on by a push-on retaining washer or a drop of threadlocker"));
    echo(str("bolts: 6 x M", bolt_d, " x ", ceil((3 * plateT + cover_off + W + 2 * side_clear + 4) / 5) * 5, " + ", 4 + (coil ? 2 * len(mag_bolts) : 0), " x M", bolt_d, " x ", ceil((2 * plateT + W + 2 * side_clear + 4) / 5) * 5, ", with nuts.  Motor (", motor, "): ",
             motor_m3 ? str("4 x M3 x ", ceil((worm_drive ? gb_wall : plateT) + 3.5))
                      : str("4 x M5 x ", ceil(((worm_drive ? gb_wall : plateT) + 12) / 5) * 5, " with nuts"),
             worm_drive ? str(".  Gearbox: 4 x M3 x ", ceil((plateT + 6) / 2) * 2) : ""));
    echo(str("bearings: ", n608, " x 608 (8 x 22 x 7 mm skateboard bearing): two on each axle",
             worm_drive ? ", one in the worm wheel and one under the worm" : "", catch_on ? ", two in the catch" : ""));
    echo(str("axles: M8 threaded rod, ", axle_len(1) == axle_len(-1) ? str("2 x ", axle_len(1)) : str("1 x ", axle_len(1), " + 1 x ", axle_len(-1)),
             " mm", catch_on ? str(" and 1 x ", catch_axle_len(), " mm for the catch") : "",
             ", with ", catch_on ? 6 : 4, " nuts and washers", worm_drive ? str(".  Worm: 8 mm pin x ", worm_pin_len, " mm") : ""));
    if (catch_on) {
        echo(str("catch: locks the shafts if the column falls faster than about ", round(catch_trip_v / 10) * 10, " mm/s (the motor would need ", round(catch_trip_rpm / 10) * 10,
                 " rpm to drive it down that fast).  Calculated, not measured: test it with a small load before you trust it.  Needs 2 pivot pins ", pinD, " mm dia x ", c_pin_len,
                 " mm and 2 x M3 x ", c_screw, " countersunk screws.  The pawls' springs are ", r2(c_lt), " mm thick"));
    }
    echo(str("column: about ", w + 2 * r_e, " x ", W, " mm in section"));
    echo(str("top plate: ", top_d, " mm across, ", top_t, " mm thick, four ", top_hole_d, " mm holes on a ", r1(2 * top_bc), " mm circle"));
    if (coil) {
        echo(str("storage: coiled, ", round(mag_turn / 36) / 10, " turns each side.  Print 2 x plate_magazine + 2 x plate_magazine_mirror, each ",
                 ceil(mag_size[0]), " x ", ceil(mag_size[1]), " mm", mag_split ? str(", cut into ", mag_tiles, " tiles") : ""));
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
    if (plateT < groove_d + 1.5)
        echo(str("WARNING: plate_t is too thin for the pin grooves, which are ", r1(groove_d), " mm deep. Raise plate_t to ", ceil((groove_d + 1.5) / k * 2) / 2,
                 roller ? " or more, or use a narrower pin_bearing." : " or more, or lower pin_stick."));
    if (roller && groove_w / 2 > r_e + 0.5)
        echo("WARNING: the pin bearings are wider than the links' knuckles, so their tracks cut under the guide blocks. Use a smaller pin_bearing, a larger knuckle_r, or a larger size.");
    if (pinD < 2 * k)
        echo(str("WARNING: ", pinD, " mm pins are thin for a machine this size. ",
                 roller ? "Choose a pin_bearing with a larger bore." : str("Set pin_d to about ", ceil(2.7 * k), ", or choose a pin_bearing.")));
    if (hub_r < sb_pocket / 2 + 2.4)
        echo("WARNING: the sprocket's hub is too small for its 608 bearing. Use more sprocket_teeth, a longer pitch, or a larger size.");
    if (gs_zc - sb_w + gear_hub_r - sb_pocket / 2 < 2.5)
        echo("WARNING: the sync gears are too thin for their bearings. Raise gear_w.");
    if (worm_drive && worm_a - worm_od / 2 < wheel_hub_r + 0.5)
        echo("WARNING: the worm wheel is too small to clear the worm with its hub. Use more worm_teeth.");
    if (xf - x_cb < 4)
        echo("WARNING: centre layer is thin. Raise chain_gap.");
    if (cheek_t < 3)
        echo(str("WARNING: the cheek round the lower pin is only ", r1(cheek_t), " mm thick at the pin, because its underside is cut back at 45 degrees to print without support. Raise t_roof to ", ceil(pin_reach + 4 - layer_gap), " or more."));
    if (w - Ro * cos(phi_tip) < r_e * 0.6)
        echo("WARNING: hook reaches the opposite pin. Raise chain_gap or lower hook_rise / hook_t / lip_t.");
    if (side_tiles > 1 || cover_tiles > 1 || mag_split)
        echo(str("tiles: bigger than the ", bed_x, " x ", bed_y, " mm bed, so cut into tiles with dovetailed seams.  Print every tile number of each: side plates 0 to ", side_tiles - 1,
                 " (", len(hs_xs) - 1, " across x ", len(hs_zs) - 1, " up), cover 0 to ", cover_tiles - 1,
                 coil ? str(", magazine plates 0 to ", mag_tiles - 1, " (", len(mag_xs) - 1, " across x ", len(mag_zs) - 1, " up)") : ""));
    if (longest(hs_xs) > tile_lim_x || longest(hs_zs) > tile_lim_y || longest(hs_cover_zs) > tile_lim_y)
        echo("WARNING: a side plate or cover tile is still too big for the bed, because a seam had to move off a shaft or a bolt. Use a larger bed or a smaller size.");
    if (coil && (longest(mag_xs) > tile_lim_x || longest(mag_zs) > tile_lim_y))
        echo("WARNING: a magazine tile is still too big for the bed. Use a larger bed, fewer links, or straight storage.");
    if (mag_split && min(tile_bolts(mag_xs, mag_zs, mag_bolts)) == 0)
        echo("WARNING: a magazine tile has no bolt of its own and is held only by its dovetails. Use fewer links or a larger bed.");
    if (min(tile_bolts(hs_xs, hs_zs, bolts)) == 0)
        echo("WARNING: a side plate tile has no bolt of its own and is held only by its dovetails. Use a larger bed.");
    for (q = concat([["a sync gear", gear_m * (gear_T + 2)], ["a sprocket", 2 * R_tip], ["the top plate", top_d]],
                    worm_drive ? [["the worm wheel", wheel_od], ["the gearbox case", 2 * gb_half + 2 * gb_wall + gb_post_d]] : []))
        if (q[1] > min(bed_x, bed_y))
            echo(str("WARNING: ", q[0], " is ", ceil(q[1]), " mm across, bigger than the bed, and cannot be cut into tiles. Use a smaller size or a larger bed."));
    if (coil && show_globe && globe_gap() < 3)
        echo("WARNING: the globe touches the coiled chain when the column is down. Raise guide_pitches or use a smaller globe.");
    if (top_bc - top_hole_d / 2 < top_boss_r + 2)
        echo("WARNING: the top plate is too small for its mounting holes. Raise top_plate_d or lower top_hole_d.");
    if (worm_drive && gb_low < plate_z0 + 0.5)
        echo("WARNING: the worm gearbox hangs below the base. Use fewer worm_teeth or more sprocket_teeth.");
    if (worm_drive && worm_gam > 9)
        echo("WARNING: the worm's lead angle is steep enough that the load may drive it backwards. Lower gear_module.");
    if (travel <= 0)
        echo("WARNING: not enough links for any travel.");
    if (catch_on) {
        if (min(norm([c_x, c_z] - [bolts[2][0], bolts[2][1]]), norm([c_x, c_z] - [bolts[4][0], bolts[4][1]])) < c_Rh + bolt_d + 1)
            echo("WARNING: the catch's cup does not fit between the cover's bolts. Use more sprocket_teeth, or turn overspeed_catch off.");
        if (catch_motor_gap() < 1)
            echo(str("WARNING: the motor", motor_brake > 0 ? " and its brake reach" : " reaches", " the overspeed catch. Use a shorter motor or brake, or turn overspeed_catch off."));
        if (c_d0 < 0.6 * c_d0aim)
            echo("WARNING: the catch's springs come out stiffer than this size needs, because they cannot be printed thinner. Expect it to trip later than the report says, and test it.");
        if (catch_trip_rpm < 900)
            echo(str("WARNING: the catch trips at about ", round(catch_trip_rpm / 10) * 10, " rpm of the motor, so driving the column down fast could set it off. Keep the motor well below that, or raise catch_hold."));
        // The pawls are drawn for a rotor whose angle falls as the column comes down.  The angle
        // also jumps back once a pitch, so look at two short steps and trust the larger.
        if (max(tau_C(ext_min + 0.4) - tau_C(ext_min + 0.2), tau_C(ext_min + 0.2) - tau_C(ext_min)) < 0)
            echo("WARNING: the catch's pawls face the wrong way for this design. Please report this.");
    }
}
