// ---------------------------------------------------------------------------
//  Where the chain goes.
//
//  Global frame: the column rises along +Z on the Z axis, the pins lie along Y.
//  Chain A is on the -X side; chain B is its mirror image, half a pitch higher.
//  s is distance along chain A's pin path: 0 where the chain leaves the
//  sprocket (the "sprocket line", Z = 0), positive up the column.  Below
//  that it wraps a quarter of the sprocket, runs straight out along the floor
//  and, with coiled storage, winds into the spiral.
// ---------------------------------------------------------------------------

CA = [-(w / 2 + Rp), 0];          // sprocket A centre (X, Z)

// the spiral: t = degrees turned since the entry point
function mag_r(t)  = mag_rout - mag_b * t * PI / 180;
function mag_pt(t, dr = 0) = mag_C + (mag_r(t) + dr) * [cos(mag_phi0 - t), sin(mag_phi0 - t)];
function mag_t(u)  = (mag_rout - sqrt(max(0, mag_rout * mag_rout - 2 * mag_b * u))) / mag_b * 180 / PI;

function path_A(s) =
    s >= 0          ? [-w / 2, s]
  : s >= -wrap_len  ? CA + Rp * [cos(s / Rp * 180 / PI), sin(s / Rp * 180 / PI)]
  : s >= -wrap_len - tail_straight ? [CA[0] + (s + wrap_len), -Rp]
  :                   mag_pt(mag_t(-s - wrap_len - tail_straight));

// path position of the pin one pitch further down the chain (bisection on chord length)
function prev_s(s, lo = undef, hi = undef, n = 26) =
    let (l = is_undef(lo) ? s - 1.35 * P : lo,
         h = is_undef(hi) ? s - 0.98 * P : hi,
         m = (l + h) / 2)
    n == 0 ? m
  : norm(path_A(m) - path_A(s)) > P ? prev_s(s, m, h, n - 1)
  :                                    prev_s(s, l, m, n - 1);

function chain_s(s0, n) = n == 0 ? [s0] : concat([s0], chain_s(prev_s(s0), n - 1));

// sprocket rotation (degrees) that puts a seat under whichever pin is on the arc
function on_arc(ss, i = 0) =
    i >= len(ss) ? 0
  : (ss[i] <= 0 && ss[i] >= -wrap_len) ? ss[i] / Rp * 180 / PI
  : on_arc(ss, i + 1);

// put a link (modelled flat, lower pin on the origin) between two pin positions
module place_link(D, U) {
    translate([D[0], W / 2, D[1]])
        rotate([0, atan2(U[0] - D[0], U[1] - D[1]), 0])
            rotate([90, 0, 0]) children();
}

// chain A with its top pin at height s0.  first/last limit which links are drawn.
module chain(s0, kind = "A", first = 0, last = 1e9, pins = true) {
    ss = chain_s(s0, links_per_chain);
    for (i = [max(0, first):min(links_per_chain - 1, last)]) {
        color(kind == "A" ? "#e8b23a" : "#3aa0c8")
            place_link(path_A(ss[i + 1]), path_A(ss[i])) link(kind);
    }
    if (pins)
        color("#c8c8c8") for (i = [max(0, first):min(links_per_chain, last + 1)])
            translate([path_A(ss[i])[0], W / 2, path_A(ss[i])[1]]) rotate([90, 0, 0]) pin();
}

module chain_A(ext, first = 0, last = 1e9, pins = true) { chain(ext, "A", first, last, pins); }
module chain_B(ext, first = 0, last = 1e9, pins = true) {
    mirror([1, 0, 0]) chain(ext + P / 2, "B", first, last, pins);
}
