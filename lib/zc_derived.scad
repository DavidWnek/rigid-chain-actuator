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

r_b = knuckle_r;                   // tongue knuckle (sprocket roller) radius
r_e = knuckle_r;                   // fork knuckle radius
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
reduction = gear_T / pinion_teeth;
travel_per_motor_rev = N * P / reduction;

// shafts (printed, one piece with each sync gear)
key_d     = 11.5;                             // D key diameter
key_flat  = 1.8;                              // depth of its flat
shaft_d   = 12.4;                             // journal through the front plate
shaft_end = 8;                                // journal in the back plate and in the cover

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

// travel
wrap_len  = Rp * 90 * PI / 180;
ext_min   = guide_h + 0.5 * P;                                // top pin of chain A, column down
ext_max   = (links_per_chain - 1) * P - wrap_len - 0.5 * P;   // leaves the last link on the sprocket side
travel    = ext_max - ext_min;

// stored chain.  "coil" winds each tail into a flat spiral beside the column;
// "straight" lets it run out along rails.  A chain bends only one way (the way
// it wraps its sprocket), so the spiral turns the same way and the chain is
// fed in from the outside.
coil       = storage == "coil";
tail_store = links_per_chain * P - ext_min - wrap_len + P;   // chain to put away past each sprocket, one pitch spare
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
ext_now = lerp(ext_min, ext_max, animate ? (1 - abs(1 - 2 * $t)) : extend);

// extension at which a full set of links sits round the sprockets (used by tools/check_fit.py)
check_base = guide_h + 1.3 * P;

function r1(v) = round(v * 10) / 10;
function r2(v) = round(v * 100) / 100;
module zc_report() {
    echo(str("pitch=", P, " check_base=", check_base, " ext_min=", ext_min, " coil=", coil ? 1 : 0, " "));
    echo(str("=== ZIP CHAIN ACTUATOR ==="));
    echo(str("travel: ", round(travel), " mm   (column top from ", round(ext_min), " to ", round(ext_max), " mm above the sprocket line)"));
    echo(str("links: ", links_per_chain, " x link A + ", links_per_chain, " x link B (mirror image)"));
    echo(str("pins: ", 2 * links_per_chain + 3, " x ", pin_d, " mm dia x ", pin_len, " mm long"));
    echo(str("bolts: 6 x M", bolt_d, " x ", ceil((3 * plate_t + cover_off + W + 2 * side_clear + 4) / 5) * 5, " + ", coil ? 13 : 3, " x M", bolt_d, " x ", ceil((2 * plate_t + W + 2 * side_clear + 4) / 5) * 5, ", with nuts.  Motor: 4 x M3 x 8"));
    echo(str("column: about ", w + 2 * r_e, " x ", W, " mm in section"));
    if (coil) {
        echo(str("storage: coiled, ", round(mag_turn / 36) / 10, " turns each side.  Print 2 x plate_magazine + 2 x plate_magazine_mirror, each ",
                 ceil(mag_size[0]), " x ", ceil(mag_size[1]), " mm"));
        echo(str("footprint: ", ceil(-2 * mag_left), " mm wide; the coils reach ", ceil(mag_top), " mm above the sprocket line"));
    } else {
        echo(str("storage: straight, ", rails_per_side, " rails per side x ", rail_len, " mm (stored chain runs ", round(links_per_chain * P - ext_min - wrap_len), " mm out from each sprocket)"));
        echo(str("footprint: ", ceil(2 * (plate_x + rails_per_side * rail_len)), " mm wide"));
    }
    echo(str("sprocket: ", N, " teeth, pitch radius ", r1(Rp), " mm; shafts ", r1(CD), " mm apart"));
    echo(str("gears: 2 x ", gear_T, "T + pinion ", pinion_teeth, "T, module ", r2(gear_m), ", reduction ", r2(reduction), ":1"));
    echo(str("drive: one motor turn lifts ", r1(travel_per_motor_rev), " mm; full travel is ", r1(travel / travel_per_motor_rev), " turns"));
    echo(str("hook: needs ", r1(hook_swing), " deg of link swing; links enter at ", r1(tilt_at_entry), " deg"));
    if (hook_swing > tilt_at_entry - 2)
        echo("WARNING: hook is too long for this sprocket. Lower hook_rise or hook_t, or use fewer sprocket teeth.");
    if (plate_t < groove_d + 1.5)
        echo("WARNING: plate_t is too thin for the pin grooves. Raise plate_t or lower pin_stick.");
    if (xf - x_cb < 4)
        echo("WARNING: centre layer is thin. Raise chain_gap.");
    if (w - Ro * cos(phi_tip) < r_e * 0.6)
        echo("WARNING: hook reaches the opposite pin. Raise chain_gap or lower hook_rise / hook_t / lip_t.");
    if (coil && (min(mag_size) > min(bed_x, bed_y) || max(mag_size) > max(bed_x, bed_y)))
        echo(str("WARNING: a magazine plate (", ceil(mag_size[0]), " x ", ceil(mag_size[1]), " mm) is bigger than the bed (", bed_x, " x ", bed_y, " mm). If your printer is larger, set bed_x and bed_y. Otherwise use fewer links, a longer tail_len, or straight storage."));
    if (coil && show_globe && globe_gap() < 3)
        echo("WARNING: the globe touches the coiled chain when the column is down. Raise guide_pitches or use a smaller globe.");
    if (travel <= 0)
        echo("WARNING: not enough links for any travel.");
}
