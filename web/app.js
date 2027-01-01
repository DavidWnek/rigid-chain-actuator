// Zip chain actuator, in the browser.
//
// The model is the same zipchain.scad that OpenSCAD opens on a desktop.  This
// page reads its Customizer comments to build the controls, runs OpenSCAD
// (WebAssembly) in workers to make one mesh per part, and then moves the
// copies itself so the column can be driven up and down without re-rendering.

import { Viewer, M, parseStl, sphereMesh, cylinderMesh, boxMesh } from './viewer.js';

const $ = (sel) => document.querySelector(sel);
const here = (path) => new URL(path, import.meta.url);
const ROOT = new URL('../', import.meta.url);

// ---- reading the model's parameters -----------------------------------------

function parseValue(text) {
  const t = text.trim();
  if (t === 'true' || t === 'false') return t === 'true';
  if (/^".*"$/.test(t)) return t.slice(1, -1);
  return Number(t);
}

// Customizer syntax:  /* [Group] */   // description   name = value; // [min:step:max] or [a, b, c]
function parseParams(src) {
  const groups = [];
  let group = null, desc = '';
  for (const raw of src.split('\n')) {
    const line = raw.trim();
    let m = line.match(/^\/\*\s*\[(.+?)\]\s*\*\/$/);
    if (m) {
      if (m[1] === 'Hidden') break;
      group = { name: m[1], params: [] };
      groups.push(group);
      desc = '';
      continue;
    }
    if (!group) continue;
    if (line.startsWith('//')) { desc = line.replace(/^\/\/\s*/, ''); continue; }
    m = line.match(/^([A-Za-z_]\w*)\s*=\s*(.+?);\s*(?:\/\/\s*\[(.*)\]\s*)?$/);
    if (m) {
      const p = { name: m[1], def: parseValue(m[2]), desc, group: group.name };
      if (m[3] !== undefined) {
        if (typeof p.def === 'number') {
          const r = m[3].split(':').map(Number);
          if (r.length === 3) [p.min, p.step, p.max] = r;
          else if (r.length === 2) { [p.min, p.max] = r; p.step = 1; }
        } else {
          p.choices = m[3].split(',').map((s) => s.trim());
        }
      }
      group.params.push(p);
    }
    desc = '';
  }
  return groups;
}

const label = (name) => {
  const s = name.replace(/_/g, ' ').replace(/\bd\b/, 'diameter').replace(/\bt\b/, 'thickness').replace(/\br\b/, 'radius');
  return s.charAt(0).toUpperCase() + s.slice(1);
};
const scadLiteral = (v) => (typeof v === 'string' ? `"${v}"` : String(v));

// ---- running OpenSCAD --------------------------------------------------------

class ScadPool {
  constructor(size, module, files) {
    this.queue = [];
    this.jobs = new Map();
    this.nextId = 1;
    this.idle = [];
    for (let i = 0; i < size; i++) {
      const w = new Worker(here('./scad-worker.js'), { type: 'module' });
      w.postMessage({ type: 'init', module, files });
      w.onmessage = (ev) => {
        const job = this.jobs.get(ev.data.id);
        this.jobs.delete(ev.data.id);
        this.idle.push(w);
        this._pump();
        if (job) job.resolve(ev.data);
      };
      w.onerror = (ev) => console.error('OpenSCAD worker failed', ev.message);
      this.idle.push(w);
    }
  }
  // tag lets a newer request throw away queued work that nobody is waiting for any more
  run(args, out, tag) {
    return new Promise((resolve, reject) => {
      this.queue.push({ id: this.nextId++, args, out, tag, resolve, reject });
      this._pump();
    });
  }
  drop(keep) {
    this.queue = this.queue.filter((j) => {
      if (j.tag === undefined || keep(j.tag)) return true;
      j.reject(new Error('superseded'));
      return false;
    });
  }
  _pump() {
    while (this.idle.length && this.queue.length) {
      const job = this.queue.shift(), w = this.idle.pop();
      this.jobs.set(job.id, job);
      w.postMessage({ type: 'run', id: job.id, args: job.args, out: job.out });
    }
  }
}

// ---- how the chain moves (mirrors lib/zc_path.scad and lib/zc_parts.scad) ---

function makeKinematics(dims, path) {
  const [P, w, W, pinD, pinLen, links, extMin, extMax, Rp, N, wrapLen, keyRot, gearT, pinionT, motorAng,
    cax, mx, mz, coil, rails, globeD, capH, floorZ, magW, magH,
    worm, wormT, wormPhase, wormY, wormZ,
    enc, encSide, encEnd, encJoins, encCorners, encFeet, roofPlain, roofPlainN,
    coilX, coilZ, coilR, /* 41 to 44, the enclosure's box, are not used here */ , , , , pinsNeeded, pinsPlate, knob, guide,
    scOn, scN, scL, scH0, scSf, scO1, scO2, scZx, scZy, scY0, scTopH, scArms, scHalf] = dims;

  // pin path of chain A: straight up the column for s >= 0, a table below that
  const pathA = (s) => {
    if (s >= 0) return [-w / 2, s];
    const u = Math.min(-s, path.length - 1);
    const i = Math.min(Math.floor(u), path.length - 2), f = u - i;
    return [path[i][0] + (path[i + 1][0] - path[i][0]) * f, path[i][1] + (path[i + 1][1] - path[i][1]) * f];
  };
  // the pin one pitch further down the chain
  const prevS = (s) => {
    let lo = s - 1.35 * P, hi = s - 0.98 * P;
    const p0 = pathA(s);
    for (let k = 0; k < 26; k++) {
      const m = (lo + hi) / 2, q = pathA(m);
      if (Math.hypot(q[0] - p0[0], q[1] - p0[1]) > P) lo = m; else hi = m;
    }
    return (lo + hi) / 2;
  };
  const chainS = (s0) => {
    const ss = [s0];
    for (let i = 0; i < links; i++) ss.push(prevS(ss[i]));
    return ss;
  };
  // sprocket A angle: a seat sits under whichever pin is on the arc.  Counting
  // the pins that have gone past keeps the angle continuous for the gears.
  const psi = (ss) => {
    for (let i = 0; i < ss.length; i++) {
      if (ss[i] <= 0 && ss[i] >= -wrapLen) return ((ss[i] / Rp) * 180) / Math.PI + (i * 360) / N;
    }
    return 0;
  };

  return {
    P, w, W, pinD, pinLen, links, extMin, extMax, Rp, N, coil: coil > 0, rails, globeD, capH, floorZ, magW, magH, cax, mx, mz,
    worm: worm > 0, knob: knob > 0, guide: guide > 0, wormY, wormZ, coilX, coilZ, coilR,
    enc: enc > 0, encSide, encEnd, encJoins, encCorners, encFeet, roofPlain, roofPlainN, roofSlots: [],
    pinsNeeded, pinsPlate,
    // the scissor stabiliser (mirrors lib/zc_scissor.scad)
    sc: scOn > 0, scN, scL, scSf, scO1, scO2, scZx, scZy, scY0, scTopH, scArms, scHalf,
    scissor(e) {
      const h = scH0 + (e - extMin) / scN;
      return { h, ang: (Math.asin(Math.min(1, h / scL)) * 180) / Math.PI };
    },
    pose(e) {
      const ssA = chainS(e), ssB = chainS(e + P / 2);
      const pinsA = ssA.map(pathA), pinsB = ssB.map(pathA);
      const rotA = psi(ssA);
      const tauA = rotA - keyRot;
      const tauB = 180 + 180 / gearT - tauA;
      const tauP = motorAng + 180 + 180 / pinionT - ((tauA - motorAng) * gearT) / pinionT;
      const tauW = wormT * tauA + wormPhase;                 // the worm turns once per wheel tooth
      return { pinsA, pinsB, rotA, rotB: tauB + keyRot, tauA, tauB, tauP, tauW };
    },
  };
}

// a link modelled flat with its lower pin on the origin, put between two pins
const placeLink = (W, D, U) =>
  M.chain(M.T(D[0], W / 2, D[1]), M.RY((Math.atan2(U[0] - D[0], U[1] - D[1]) * 180) / Math.PI), M.RX(90));
// turn something that was rendered in place about a shaft (shafts lie along Y)
const spin = (x, z, deg, shiftX = 0) => M.chain(M.T(x + shiftX, 0, z), M.RY(-deg), M.T(-x, 0, -z));
// the same for the worm, whose axis lies along X
const spinX = (y, z, deg) => M.chain(M.T(0, y, z), M.RX(-deg), M.T(0, -y, -z));
const MIRROR_X = M.S(-1, 1, 1);

const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);
const COLORS = {
  linkA: rgb('#e8b23a'), linkB: rgb('#3aa0c8'), pin: rgb('#c9ccd1'), cap: rgb('#8a63b8'),
  sprocket: rgb('#8a8f98'), gear: rgb('#5b8c5a'), pinion: rgb('#d9534f'), plate: rgb('#d8d4cc'),
  store: rgb('#b9b4aa'), motor: rgb('#3d4046'), globe: rgb('#ffffff'), board: rgb('#6b5a48'),
  wheel: rgb('#c9a227'), gearbox: rgb('#9aa7b4'), enc: rgb('#39424f'), guide: rgb('#3fa7a0'),
  scFrame: rgb('#566573'), scArm: rgb('#e08e45'),
};

// ---- the page ----------------------------------------------------------------

const PART_NAMES = ['link', 'cap', 'sprocket', 'gear', 'pinion', 'worm', 'knob', 'wheel', 'gearbox', 'drive', 'plain', 'cover', 'motor', 'guide', 'sc_base', 'sc_top', 'sc_arm',
  'store_front', 'store_back', 'enc_near', 'enc_rest'];
// which of them a design has
const hasPart = (k, n) =>
  n === 'store_back' ? k.coil
  : n === 'store_front' ? k.coil || k.rails > 0
  : n === 'pinion' ? !k.worm
  : n === 'worm' || n === 'wheel' || n === 'gearbox' ? k.worm
  : n === 'knob' ? k.knob
  : n === 'guide' ? k.guide
  : n === 'sc_base' || n === 'sc_top' || n === 'sc_arm' ? k.sc
  : n === 'enc_near' || n === 'enc_rest' ? k.enc
  : true;
const VIEW_ONLY = new Set(['part', 'extend', 'animate', 'cutaway', 'show_globe', 'enc_tile']);

const state = {
  groups: [], params: new Map(), values: {},
  extend: 0.6, cutaway: true, globe: true, playing: false, playDir: 1, playRate: 1, started: false, look: 'all',
  generation: 0, kin: null, boxes: {}, lastRadius: 0,
};
let viewer, pool;


function setStatus(text, busy) {
  const el = $('#status');
  el.textContent = text || '';
  el.classList.toggle('show', !!text);
  el.classList.toggle('busy', !!busy);
}

function defineArgs() {
  const args = [];
  for (const p of state.params.values()) {
    if (VIEW_ONLY.has(p.name)) continue;
    const v = state.values[p.name];
    if (v !== p.def) args.push('-D', `${p.name}=${scadLiteral(v)}`);
  }
  return args;
}

function flagsText() {
  const a = defineArgs();
  const out = [];
  for (let i = 0; i < a.length; i += 2) out.push(`-D '${a[i + 1]}'`);
  return out.join(' ');
}

function writeHash() {
  const parts = [];
  for (const p of state.params.values()) {
    if (VIEW_ONLY.has(p.name)) continue;
    if (state.values[p.name] !== p.def) parts.push(`${p.name}=${encodeURIComponent(state.values[p.name])}`);
  }
  history.replaceState(null, '', parts.length ? '#' + parts.join('&') : location.pathname + location.search);
}

function readHash() {
  for (const kv of location.hash.slice(1).split('&')) {
    const [k, v] = kv.split('=');
    const p = state.params.get(k);
    if (!p || VIEW_ONLY.has(k) || v === undefined) continue;
    setValue(p, decodeURIComponent(v));
  }
}

function setValue(p, raw) {
  let v = raw;
  if (typeof p.def === 'number') {
    v = Number(raw);
    if (!Number.isFinite(v)) return;
    if (p.min !== undefined) v = Math.min(p.max, Math.max(p.min, v));
  } else if (typeof p.def === 'boolean') {
    v = raw === true || raw === 'true';
  } else if (p.choices && !p.choices.includes(v)) {
    return;
  }
  state.values[p.name] = v;
}

function syncControls() {
  for (const p of state.params.values()) {
    const v = state.values[p.name];
    for (const el of document.querySelectorAll(`[data-param="${p.name}"]`)) {
      if (el.type === 'checkbox') el.checked = v;
      else el.value = v;
    }
    const row = document.querySelector(`[data-row="${p.name}"]`);
    if (row) row.classList.toggle('changed', v !== p.def);
  }
}

let rebuildTimer = 0;
function changed() {
  syncControls();
  writeHash();
  $('#flags').textContent = flagsText() || '(defaults)';
  clearTimeout(rebuildTimer);
  rebuildTimer = setTimeout(rebuild, 350);
}

function buildControls(presets) {
  const host = $('#params');
  host.textContent = '';

  const pre = document.createElement('label');
  pre.className = 'preset';
  pre.innerHTML = '<span>Preset</span>';
  const sel = document.createElement('select');
  sel.innerHTML = '<option value="">Defaults</option>' + Object.keys(presets).map((n) => `<option>${n}</option>`).join('');
  sel.addEventListener('change', () => {
    for (const p of state.params.values()) if (!VIEW_ONLY.has(p.name)) state.values[p.name] = p.def;
    const set = presets[sel.value] || {};
    for (const [k, v] of Object.entries(set)) { const p = state.params.get(k); if (p) setValue(p, v); }
    changed();
  });
  pre.appendChild(sel);
  host.appendChild(pre);

  const open = new Set(['Travel', 'Storage', 'Chain']);
  for (const g of state.groups) {
    if (g.name === 'View') continue;
    const det = document.createElement('details');
    det.open = open.has(g.name);
    const sum = document.createElement('summary');
    sum.textContent = g.name.replace(/ - .*/, '');
    det.appendChild(sum);
    for (const p of g.params) {
      if (VIEW_ONLY.has(p.name)) continue;
      const row = document.createElement('div');
      row.className = 'param';
      row.dataset.row = p.name;
      const head = document.createElement('div');
      head.className = 'head';
      const name = document.createElement('span');
      name.className = 'name';
      name.textContent = label(p.name);
      head.appendChild(name);
      let main;
      if (typeof p.def === 'boolean') {
        main = document.createElement('input');
        main.type = 'checkbox';
        main.addEventListener('change', () => { state.values[p.name] = main.checked; changed(); });
        head.appendChild(main);
      } else if (p.choices) {
        main = document.createElement('select');
        main.innerHTML = p.choices.map((c) => `<option>${c}</option>`).join('');
        main.addEventListener('change', () => { setValue(p, main.value); changed(); });
        head.appendChild(main);
      } else {
        const num = document.createElement('input');
        num.type = 'number';
        if (p.min !== undefined) { num.min = p.min; num.max = p.max; num.step = p.step; }
        num.dataset.param = p.name;
        num.setAttribute('aria-label', label(p.name));
        num.addEventListener('change', () => { setValue(p, num.value); changed(); });
        head.appendChild(num);
        if (p.min !== undefined) {
          main = document.createElement('input');
          main.type = 'range';
          main.min = p.min; main.max = p.max; main.step = p.step;
          main.addEventListener('input', () => { setValue(p, main.value); changed(); });
        }
      }
      row.appendChild(head);
      if (main) {
        main.dataset.param = p.name;
        main.setAttribute('aria-label', label(p.name) + (main.type === 'range' ? ' slider' : ''));
        if (main.type === 'range') row.appendChild(main);
      }
      if (p.desc) {
        const d = document.createElement('p');
        d.className = 'desc';
        d.textContent = p.desc;
        row.appendChild(d);
      }
      det.appendChild(row);
    }
    host.appendChild(det);
  }
  const reset = document.createElement('button');
  reset.className = 'ghost';
  reset.textContent = 'Reset everything';
  reset.addEventListener('click', () => { sel.value = ''; sel.dispatchEvent(new Event('change')); });
  host.appendChild(reset);
}

// ---- rendering a design ------------------------------------------------------

function parseEcho(log, echoFile) {
  const text = (echoFile ? new TextDecoder().decode(echoFile) : '') + '\n' + log.join('\n');
  const out = { dims: null, path: null, slots: [], report: [], warnings: [] };
  const seen = new Set();
  for (const line of text.split('\n')) {
    const m = line.match(/^ECHO: "(.*)"\s*$/);
    if (!m || seen.has(m[1])) continue;
    seen.add(m[1]);
    const s = m[1];
    if (s.startsWith('ZC|dims|')) out.dims = JSON.parse(s.slice(8));
    else if (s.startsWith('ZC|path|')) out.path = JSON.parse(s.slice(8));
    else if (s.startsWith('ZC|slots|')) out.slots = JSON.parse(s.slice(9));
    else if (s.startsWith('WARNING')) out.warnings.push(s.replace(/^WARNING:\s*/, ''));
    else if (!s.startsWith('pitch=') && !s.startsWith('===')) out.report.push(s);
  }
  return out;
}

async function rebuild() {
  const gen = ++state.generation, t0 = performance.now();
  pool.drop((tag) => tag === gen);
  const defs = defineArgs();
  const base = ['/zc/zipchain.scad', ...defs];
  setStatus('Working out the geometry…', true);
  try {
    const metaRun = await pool.run([...base, '-D', 'part="web_meta"', '-o', '/out.echo'], '/out.echo', gen);
    if (gen !== state.generation) return;
    const meta = parseEcho(metaRun.log, metaRun.data);
    if (!meta.dims || !meta.path) throw new Error('OpenSCAD could not evaluate this design:\n' + metaRun.log.slice(-6).join('\n'));
    const kin = makeKinematics(meta.dims, meta.path);
    kin.roofSlots = meta.slots;
    const wanted = PART_NAMES.filter((n) => hasPart(kin, n));
    let done = 0;
    const meshes = await Promise.all(wanted.map(async (name) => {
      const r = await pool.run([...base, '-D', 'part="web"', '-D', `web_name="${name}"`, '--export-format=binstl', '-o', '/out.stl'], '/out.stl', gen);
      if (gen !== state.generation) throw new Error('superseded');
      setStatus(`Rendering parts ${++done} / ${wanted.length}`, true);
      if (!r.data) throw new Error(`OpenSCAD could not make "${name}":\n` + r.log.filter((l) => /ERROR|WARNING/.test(l)).slice(-4).join('\n'));
      return [name, parseStl(r.data)];
    }));
    if (gen !== state.generation) return;

    console.info(`zip chain: ${wanted.length} parts in ${Math.round(performance.now() - t0)} ms`);
    for (const name of PART_NAMES) viewer.setMesh(name, null);
    state.boxes = {};
    for (const [name, mesh] of meshes) { viewer.setMesh(name, mesh); state.boxes[name] = mesh.box; }
    state.kin = kin;
    showReport(meta, kin);
    showFiles(kin);
    $('#look-coil').hidden = !kin.coil;
    drawScene();
    // a close-up keeps its camera; the whole view follows the design's size
    if (state.look === 'coil' && !kin.coil) look('all');
    else if (state.look === 'all') frame(false);
    setStatus('');
    // run it the first time a design appears, so the page opens moving
    if (!state.started) {
      state.started = true;
      if (!matchMedia('(prefers-reduced-motion: reduce)').matches) { state.playing = true; syncPlay(); }
    }
  } catch (e) {
    if (e.message === 'superseded') return;
    console.error(e);
    setStatus(e.message, false);
    $('#status').classList.add('error');
    return;
  }
  $('#status').classList.remove('error');
}

function sceneBox() {
  const k = state.kin;
  if (!k) return [[-300, -60, -80], [300, 60, 600]];
  const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity];
  for (const name of ['drive', 'cover', 'motor', 'store_front', 'gearbox', 'enc_rest', 'sc_base']) {
    const b = state.boxes[name];
    if (!b) continue;
    for (let i = 0; i < 3; i++) { lo[i] = Math.min(lo[i], b[0][i]); hi[i] = Math.max(hi[i], b[1][i]); }
  }
  const top = k.extMax + k.capH + (k.sc ? k.scTopH : 0) + (state.globe ? k.globeD : 0);
  hi[2] = Math.max(hi[2], top);
  if (state.globe) { lo[0] = Math.min(lo[0], -k.globeD / 2); hi[0] = Math.max(hi[0], k.globeD / 2); }
  return [lo, hi];
}

// keep the user's view unless the design changed size a lot
function frame(force) {
  const box = sceneBox();
  const r = Math.hypot(box[1][0] - box[0][0], box[1][1] - box[0][1], box[1][2] - box[0][2]) / 2;
  if (force || Math.abs(r - state.lastRadius) > 0.12 * state.lastRadius) {
    viewer.fit(box);
    state.lastRadius = r;
  }
}

function drawScene() {
  const k = state.kin;
  if (!k) return;
  const e = k.extMin + (k.extMax - k.extMin) * state.extend;
  const pose = k.pose(e);
  const items = [];
  const add = (mesh, m, color, alpha) => items.push({ mesh, m, color, alpha });

  for (let i = 0; i < k.links; i++) {
    add('link', placeLink(k.W, pose.pinsA[i + 1], pose.pinsA[i]), COLORS.linkA);
    add('link', M.mul(MIRROR_X, placeLink(k.W, pose.pinsB[i + 1], pose.pinsB[i])), COLORS.linkB);
  }
  const pinScale = M.S(k.pinD, k.pinLen, k.pinD);
  for (const p of pose.pinsA) add('pin', M.mul(M.T(p[0], 0, p[1]), pinScale), COLORS.pin);
  for (const p of pose.pinsB) add('pin', M.mul(M.T(-p[0], 0, p[1]), pinScale), COLORS.pin);

  add('cap', M.T(0, 0, e), COLORS.cap);
  add('sprocket', spin(k.cax, 0, pose.rotA), COLORS.sprocket);
  add('sprocket', spin(k.cax, 0, pose.rotB, -2 * k.cax), COLORS.sprocket);
  add('gear', spin(k.cax, 0, pose.tauA), COLORS.gear);
  add('gear', spin(k.cax, 0, pose.tauB, -2 * k.cax), COLORS.gear);
  const I = M.ident();
  if (k.worm) {
    add('wheel', spin(k.cax, 0, pose.tauA), COLORS.wheel);
    add('worm', spinX(k.wormY, k.wormZ, pose.tauW), COLORS.pinion);
    if (k.knob) add('knob', spinX(k.wormY, k.wormZ, pose.tauW), COLORS.wheel);
    add('gearbox', I, COLORS.gearbox, state.cutaway ? 0.3 : 1);
  } else {
    add('pinion', spin(k.mx, k.mz, pose.tauP), COLORS.pinion);
  }

  add('drive', I, COLORS.plate);
  add('motor', I, COLORS.motor);
  if (k.guide) add('guide', I, COLORS.guide);
  if (k.sc) {
    add('sc_base', I, COLORS.scFrame);
    add('sc_top', M.T(0, 0, e), COLORS.cap);
    // four sides: +Y, -Y, -X, +X.  Each arm is drawn about its own middle pin.
    const { h, ang } = k.scissor(e);
    const cx = k.scSf + (k.scL / 2) * Math.cos((ang * Math.PI) / 180);
    const sides = [M.ident(), M.S(1, -1, 1), M.RZ(90), M.mul(M.S(-1, 1, 1), M.RZ(90))];
    sides.forEach((side, i) => {
      const at = M.mul(M.T(0, k.scY0, i < 2 ? k.scZx : k.scZy), side);
      for (let j = 0; j < k.scN; j++) {
        add('sc_arm', M.chain(at, M.T(cx, k.scO1, (j + 0.5) * h), M.RY(-ang)), COLORS.scArm);
        add('sc_arm', M.chain(at, M.T(cx, k.scO2, (j + 0.5) * h), M.RY(ang)), COLORS.scArm);
      }
    });
  }
  add('store_front', I, COLORS.store);
  add('cover', I, COLORS.plate, state.cutaway ? 0.22 : 1);
  if (!state.cutaway) {
    add('plain', I, COLORS.plate);
    add('store_back', I, COLORS.store);
  }
  if (k.enc) {
    add('enc_rest', I, COLORS.enc);
    if (!state.cutaway) add('enc_near', I, COLORS.enc);
  }
  // the board everything is screwed to
  const box = sceneBox();
  const bw = Math.max(-box[0][0], box[1][0]) * 2 + 60;
  const by0 = Math.min(-90, box[0][1] - 30), by1 = Math.max(90, box[1][1] + 30);
  add('box', M.mul(M.T(0, (by0 + by1) / 2, k.floorZ - 9), M.S(bw, by1 - by0, 18)), COLORS.board);

  if (state.globe) {
    const r = k.globeD / 2;
    add('sphere', M.mul(M.T(0, 0, e + k.capH + (k.sc ? k.scTopH : 0) + r), M.S(r, r, r)), COLORS.globe, 0.82);
  }
  viewer.setItems(items);

  $('#extend-read').textContent = `${Math.round(e)} mm`;
}

function showReport(meta, k) {
  const host = $('#report');
  host.textContent = '';
  for (const wtext of meta.warnings) {
    const d = document.createElement('p');
    d.className = 'warning';
    d.textContent = wtext;
    host.appendChild(d);
  }
  const dl = document.createElement('dl');
  for (const line of meta.report) {
    const i = line.indexOf(':');
    const dt = document.createElement('dt'), dd = document.createElement('dd');
    if (i > 0 && i < 24) { dt.textContent = line.slice(0, i); dd.textContent = line.slice(i + 1).trim(); }
    else { dt.textContent = ''; dd.textContent = line; }
    dl.append(dt, dd);
  }
  host.appendChild(dl);
  $('#headline').textContent = `${Math.round(k.extMax - k.extMin)} mm of travel`;
}

// ---- downloads ---------------------------------------------------------------

// [part, what it is, file name if not the part's own, extra OpenSCAD settings]
function fileList(k) {
  const list = [
    ['links_A', `A links, a bed full (${k.links} needed)`], ['links_B', `B links, a bed full (${k.links} needed)`],
    ['link_A', 'one A link'], ['link_B', 'one B link'],
    ['pins', `printed pins × ${k.pinsPlate} (${k.pinsNeeded} needed), in place of steel pins`], ['pin', 'one printed pin'],
    ['sprocket', 'sprocket × 2'], ['gear', 'gear and shaft × 2'],
  ];
  if (k.worm) list.push(['worm', 'worm (print standing up)'], ['worm_wheel', 'worm wheel'], ['gearbox', 'gearbox case']);
  if (k.knob) list.push(['knob', 'thumb knob for the worm']);
  if (!k.worm) list.push(['pinion', 'motor pinion']);
  list.push(['side_drive', 'drive side plate'], ['side_plain', 'plain side plate'], ['cover', 'gear cover'],
    ['cap', 'cap'], ['top', 'top plate']);
  if (k.guide) list.push(['guide', 'column guide (print top face down)']);
  if (k.sc) list.push(['sc_arms', `scissor arms, a bed full (${k.scArms} needed)`], ['sc_arm', 'one scissor arm'],
    ['sc_rail', 'scissor frame rail × 8'], ['sc_leg', 'scissor frame leg × 4'], ['sc_block', 'scissor top frame corner × 4'],
    ['sc_foot', 'scissor leg foot × 4'], ['sc_bridge', 'scissor bridge × 2'], ['sc_spacers', 'scissor spacers × 8']);
  if (k.coil) list.push(['magazine', 'magazine plate × 2'], ['magazine_mirror', 'magazine plate, mirrored × 2']);
  else if (k.rails > 0) list.push(['rail', `tail rail × ${2 * k.rails}`]);
  if (k.enc) {
    list.push(['enc_side', `enclosure, front and back tile × ${k.encSide}`], ['enc_end', `enclosure, end tile × ${k.encEnd}`]);
    if (k.roofPlainN > 0) list.push(['enc_roof', `enclosure, roof tile × ${k.roofPlainN}`, 'enc_roof', ['-D', `enc_tile=${k.roofPlain}`]]);
    k.roofSlots.forEach((t, i) => list.push(['enc_roof', 'enclosure, roof tile with the slot',
      k.roofSlots.length > 1 ? `enc_roof_slot_${i + 1}` : 'enc_roof_slot', ['-D', `enc_tile=${t}`]]));
    list.push(['enc_corners', `enclosure, ${k.encCorners} corner strips`]);
    if (k.encJoins > 0) list.push(['enc_joins', `enclosure, ${k.encJoins} joining strips`]);
    list.push(['enc_feet', `enclosure, ${k.encFeet} foot clips`]);
  }
  return list.map(([part, text, file, extra]) => ({ part, text, file: file || part, extra: extra || [] }));
}

async function renderPart(part, extra = []) {
  const r = await pool.run(['/zc/zipchain.scad', ...defineArgs(), ...extra, '-D', `part="plate_${part}"`, '--export-format=binstl', '-o', '/out.stl'], '/out.stl');
  if (!r.data) throw new Error(`OpenSCAD could not make ${part}`);
  return r.data;
}

function save(bytes, name, type) {
  const a = document.createElement('a');
  a.href = URL.createObjectURL(new Blob([bytes], { type }));
  a.download = name;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 10000);
}

function showFiles(k) {
  const host = $('#files');
  host.textContent = '';
  for (const { part, text, file, extra } of fileList(k)) {
    const b = document.createElement('button');
    b.className = 'file';
    b.innerHTML = `<span></span><code>${file}.stl</code>`;
    b.firstChild.textContent = text;
    b.addEventListener('click', async () => {
      b.disabled = true;
      try { save(await renderPart(part, extra), `zipchain-${file}.stl`, 'model/stl'); }
      catch (e) { setStatus(e.message, false); }
      b.disabled = false;
    });
    host.appendChild(b);
  }
}

// a zip file with nothing compressed: enough to hand over a set of STLs
function zipStore(entries) {
  const table = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[n] = c >>> 0;
  }
  const crc32 = (b) => { let c = 0xffffffff; for (let i = 0; i < b.length; i++) c = table[(c ^ b[i]) & 0xff] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
  const enc = new TextEncoder();
  const chunks = [], central = [];
  let offset = 0;
  for (const { name, data } of entries) {
    const nm = enc.encode(name), crc = crc32(data);
    const head = new DataView(new ArrayBuffer(30));
    head.setUint32(0, 0x04034b50, true); head.setUint16(4, 20, true); head.setUint32(14, crc, true);
    head.setUint32(18, data.length, true); head.setUint32(22, data.length, true); head.setUint16(26, nm.length, true);
    chunks.push(new Uint8Array(head.buffer), nm, data);
    const cen = new DataView(new ArrayBuffer(46));
    cen.setUint32(0, 0x02014b50, true); cen.setUint16(4, 20, true); cen.setUint16(6, 20, true); cen.setUint32(16, crc, true);
    cen.setUint32(20, data.length, true); cen.setUint32(24, data.length, true); cen.setUint16(28, nm.length, true);
    cen.setUint32(42, offset, true);
    central.push(new Uint8Array(cen.buffer), nm);
    offset += 30 + nm.length + data.length;
  }
  const cenSize = central.reduce((n, c) => n + c.length, 0);
  const end = new DataView(new ArrayBuffer(22));
  end.setUint32(0, 0x06054b50, true); end.setUint16(8, entries.length, true); end.setUint16(10, entries.length, true);
  end.setUint32(12, cenSize, true); end.setUint32(16, offset, true);
  return new Blob([...chunks, ...central, new Uint8Array(end.buffer)], { type: 'application/zip' });
}

async function downloadAll() {
  const btn = $('#all');
  const k = state.kin;
  if (!k) return;
  btn.disabled = true;
  const list = fileList(k);
  let done = 0;
  try {
    const entries = await Promise.all(list.map(async ({ part, file, extra }) => {
      const data = await renderPart(part, extra);
      btn.textContent = `Rendering ${++done} / ${list.length}…`;
      return { name: `zipchain-${file}.stl`, data };
    }));
    const notes = [`Zip chain actuator`, `Made at ${location.href}`, '', `OpenSCAD settings: ${flagsText() || '(defaults)'}`, '',
      ...$('#report').innerText.split('\n')].join('\n');
    entries.push({ name: 'README.txt', data: new TextEncoder().encode(notes) });
    save(zipStore(entries), 'zipchain-stl.zip', 'application/zip');
  } catch (e) {
    setStatus(e.message, false);
  }
  btn.textContent = 'Download all as .zip';
  btn.disabled = false;
}

// ---- what to look at -----------------------------------------------------------

function syncPlay() {
  $('#play').textContent = state.playing ? 'Pause' : 'Play';
  $('#play').setAttribute('aria-pressed', state.playing);
}

// Close-ups run slower, so there is time to see a link lock or a turn wind on.
function look(what) {
  const k = state.kin;
  if (!k) return;
  state.look = what;
  for (const b of document.querySelectorAll('.views button')) b.setAttribute('aria-pressed', b.dataset.look === what);
  if (what === 'all') {
    state.playRate = 1;
    viewer.cam.az = -68; viewer.cam.el = 14;
    frame(true);
    return;
  }
  // the near plate and panel are in the way of both close-ups
  if (!state.cutaway) { state.cutaway = true; $('#cutaway').checked = true; }
  const y = k.W / 2 + 8;
  if (what === 'zip') {
    state.playRate = 0.22;
    viewer.cam.az = -82; viewer.cam.el = 6;
    const hx = k.w / 2 + 2 * k.Rp + k.P;
    viewer.fit([[-hx, -y, -k.Rp - 1.2 * k.P], [hx, y, k.Rp + 3.5 * k.P]]);
  } else {
    state.playRate = 0.4;
    viewer.cam.az = -84; viewer.cam.el = 5;
    viewer.fit([[k.coilX - k.coilR - 6, -y, Math.min(k.floorZ, k.coilZ - k.coilR - 6)], [k.cax + k.Rp + 6, y, k.coilZ + k.coilR + 6]]);
  }
  if (!state.playing) { state.playing = true; syncPlay(); }
  drawScene();
}

// handy in the browser console
window.zipchain = { state, renderPart, zipStore, fileList, rebuild, look, get viewer() { return viewer; } };

// ---- start -------------------------------------------------------------------

async function main() {
  try {
    viewer = new Viewer($('#view'));
  } catch (e) {
    setStatus(e.message, false);
    return;
  }
  viewer.setMesh('sphere', sphereMesh());
  viewer.setMesh('pin', cylinderMesh());
  viewer.setMesh('box', boxMesh());

  setStatus('Loading the model…', true);
  const text = async (path) => {
    const r = await fetch(new URL(path, ROOT));
    if (!r.ok) throw new Error(`could not load ${path}`);
    return r.text();
  };
  const mainSrc = await text('zipchain.scad');
  const files = { 'zipchain.scad': mainSrc };
  const includes = [...mainSrc.matchAll(/^include\s*<(.+?)>/gm)].map((m) => m[1]);
  await Promise.all(includes.map(async (p) => { files[p] = await text(p); }));
  const presets = (JSON.parse(await text('zipchain.json')).parameterSets) || {};

  state.groups = parseParams(mainSrc);
  for (const g of state.groups) for (const p of g.params) { state.params.set(p.name, p); state.values[p.name] = p.def; }
  state.extend = state.values.extend;
  buildControls(presets);
  readHash();
  syncControls();
  $('#flags').textContent = flagsText() || '(defaults)';

  setStatus('Loading OpenSCAD (11 MB, once)…', true);
  const module = await WebAssembly.compileStreaming(fetch(here('./vendor/openscad/openscad.wasm')));
  const size = Math.max(2, Math.min(4, (navigator.hardwareConcurrency || 4) - 1));
  pool = new ScadPool(size, module, files);

  // view controls
  const ext = $('#extend');
  ext.value = state.extend;
  ext.addEventListener('input', () => { state.extend = Number(ext.value); state.playing = false; syncPlay(); drawScene(); });
  $('#play').addEventListener('click', () => { state.playing = !state.playing; syncPlay(); });
  $('#cutaway').addEventListener('change', (ev) => { state.cutaway = ev.target.checked; drawScene(); });
  $('#globe').addEventListener('change', (ev) => { state.globe = ev.target.checked; drawScene(); });
  for (const b of document.querySelectorAll('.views button')) b.addEventListener('click', () => look(b.dataset.look));
  $('#all').addEventListener('click', downloadAll);
  $('#copy').addEventListener('click', async () => {
    await navigator.clipboard.writeText(flagsText());
    $('#copy').textContent = 'Copied';
    setTimeout(() => { $('#copy').textContent = 'Copy'; }, 1200);
  });
  window.addEventListener('hashchange', () => { readHash(); changed(); });

  let last = performance.now();
  viewer.onFrame = () => {
    const now = performance.now(), dt = Math.min(0.1, (now - last) / 1000);
    last = now;
    if (!state.playing || !state.kin) return;
    state.extend += (state.playDir * state.playRate * dt) / 7;     // seven seconds each way, slower in a close-up
    if (state.extend >= 1) { state.extend = 1; state.playDir = -1; }
    if (state.extend <= 0) { state.extend = 0; state.playDir = 1; }
    ext.value = state.extend;
    drawScene();
  };

  await rebuild();
}

main().catch((e) => {
  console.error(e);
  setStatus(e.message, false);
  $('#status').classList.add('error');
});
