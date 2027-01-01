// A small WebGL viewer: flat-shaded triangle meshes, each drawn any number of
// times with its own matrix and colour, and an orbit camera.  Z is up.

const DEG = Math.PI / 180;

// 4x4 matrices, column-major (the layout WebGL wants)
export const M = {
  ident: () => new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
  mul(a, b) {
    const o = new Float32Array(16);
    for (let c = 0; c < 4; c++) {
      for (let r = 0; r < 4; r++) {
        o[c * 4 + r] = a[r] * b[c * 4] + a[4 + r] * b[c * 4 + 1] + a[8 + r] * b[c * 4 + 2] + a[12 + r] * b[c * 4 + 3];
      }
    }
    return o;
  },
  chain(...ms) { return ms.reduce((a, b) => M.mul(a, b)); },
  T: (x, y, z) => new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, x, y, z, 1]),
  S: (x, y, z) => new Float32Array([x, 0, 0, 0, 0, y, 0, 0, 0, 0, z, 0, 0, 0, 0, 1]),
  RX(deg) {
    const c = Math.cos(deg * DEG), s = Math.sin(deg * DEG);
    return new Float32Array([1, 0, 0, 0, 0, c, s, 0, 0, -s, c, 0, 0, 0, 0, 1]);
  },
  RY(deg) {
    const c = Math.cos(deg * DEG), s = Math.sin(deg * DEG);
    return new Float32Array([c, 0, -s, 0, 0, 1, 0, 0, s, 0, c, 0, 0, 0, 0, 1]);
  },
  RZ(deg) {
    const c = Math.cos(deg * DEG), s = Math.sin(deg * DEG);
    return new Float32Array([c, s, 0, 0, -s, c, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
  },
  perspective(fovy, aspect, near, far) {
    const f = 1 / Math.tan((fovy * DEG) / 2), nf = 1 / (near - far);
    return new Float32Array([f / aspect, 0, 0, 0, 0, f, 0, 0, 0, 0, (far + near) * nf, -1, 0, 0, 2 * far * near * nf, 0]);
  },
  lookAt(eye, at, up) {
    const z = norm3(sub3(eye, at)), x = norm3(cross3(up, z)), y = cross3(z, x);
    return new Float32Array([
      x[0], y[0], z[0], 0, x[1], y[1], z[1], 0, x[2], y[2], z[2], 0,
      -dot3(x, eye), -dot3(y, eye), -dot3(z, eye), 1]);
  },
};
const sub3 = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const dot3 = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross3 = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const norm3 = (a) => { const l = Math.hypot(a[0], a[1], a[2]) || 1; return [a[0] / l, a[1] / l, a[2] / l]; };

const VS = `
attribute vec3 aPos;
attribute vec3 aNor;
uniform mat4 uProj, uView, uModel;
varying vec3 vN;
varying vec3 vP;
void main() {
  vec4 vp = uView * (uModel * vec4(aPos, 1.0));
  vP = vp.xyz;
  vN = mat3(uView) * (mat3(uModel) * aNor);
  gl_Position = uProj * vp;
}`;

const FS = `
precision mediump float;
uniform vec3 uColor;
uniform float uAlpha;
varying vec3 vN;
varying vec3 vP;
void main() {
  vec3 n = normalize(vN);
  vec3 v = normalize(-vP);
  if (dot(n, v) < 0.0) n = -n;
  vec3 l1 = normalize(vec3(-0.40, 0.60, 0.70));
  vec3 l2 = normalize(vec3(0.65, -0.15, 0.45));
  float d = 0.66 * max(dot(n, l1), 0.0) + 0.24 * max(dot(n, l2), 0.0);
  float s = pow(max(dot(n, normalize(l1 + v)), 0.0), 48.0) * 0.16;
  float rim = pow(1.0 - max(dot(n, v), 0.0), 3.0);
  vec3 c = uColor * (0.36 + d) * (1.0 - 0.22 * rim) + s;
  gl_FragColor = vec4(c, uAlpha);
}`;

export class Viewer {
  constructor(canvas) {
    this.canvas = canvas;
    const gl = canvas.getContext('webgl', { antialias: true, alpha: true, premultipliedAlpha: false });
    if (!gl) throw new Error('WebGL is not available in this browser');
    this.gl = gl;
    this.meshes = new Map();
    this.items = [];
    this.cam = { target: [0, 0, 150], az: -68, el: 14, dist: 1200 };
    this.radius = 500;
    this.dirty = true;
    this.onFrame = null;

    const prog = gl.createProgram();
    for (const [type, src] of [[gl.VERTEX_SHADER, VS], [gl.FRAGMENT_SHADER, FS]]) {
      const sh = gl.createShader(type);
      gl.shaderSource(sh, src);
      gl.compileShader(sh);
      if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(sh));
      gl.attachShader(prog, sh);
    }
    gl.linkProgram(prog);
    if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(prog));
    gl.useProgram(prog);
    this.loc = {
      aPos: gl.getAttribLocation(prog, 'aPos'), aNor: gl.getAttribLocation(prog, 'aNor'),
      uProj: gl.getUniformLocation(prog, 'uProj'), uView: gl.getUniformLocation(prog, 'uView'),
      uModel: gl.getUniformLocation(prog, 'uModel'), uColor: gl.getUniformLocation(prog, 'uColor'),
      uAlpha: gl.getUniformLocation(prog, 'uAlpha'),
    };
    gl.enableVertexAttribArray(this.loc.aPos);
    gl.enableVertexAttribArray(this.loc.aNor);
    gl.enable(gl.DEPTH_TEST);
    gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);

    this._controls();
    new ResizeObserver(() => { this.dirty = true; }).observe(canvas);
    const loop = () => {
      if (this.onFrame) this.onFrame();
      if (this.dirty) { this.dirty = false; this._render(); }
      requestAnimationFrame(loop);
    };
    requestAnimationFrame(loop);
  }

  // mesh = { data: Float32Array of [x,y,z, nx,ny,nz] per vertex, count }
  setMesh(name, mesh) {
    const gl = this.gl;
    const old = this.meshes.get(name);
    if (old) gl.deleteBuffer(old.buf);
    if (!mesh) { this.meshes.delete(name); return; }
    const buf = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, buf);
    gl.bufferData(gl.ARRAY_BUFFER, mesh.data, gl.STATIC_DRAW);
    this.meshes.set(name, { buf, count: mesh.count });
    this.dirty = true;
  }

  // items = [{ mesh, m, color: [r,g,b] 0..1, alpha }]
  setItems(items) { this.items = items; this.dirty = true; }

  // Frame a box given as [[x0,y0,z0],[x1,y1,z1]] from the current direction.
  // pad = fractions of the view to keep clear at the top, bottom and sides.
  fit(box, pad = { top: 0.09, bottom: 0.17, side: 0.05 }) {
    const c = [0, 1, 2].map((i) => (box[0][i] + box[1][i]) / 2);
    const a = this.cam.az * DEG, e = this.cam.el * DEG;
    const right = [-Math.sin(a), Math.cos(a), 0];
    const up = [-Math.sin(e) * Math.cos(a), -Math.sin(e) * Math.sin(a), Math.cos(e)];
    const back = [Math.cos(e) * Math.cos(a), Math.cos(e) * Math.sin(a), Math.sin(e)];   // toward the eye
    const aspect = this.canvas.clientWidth / Math.max(1, this.canvas.clientHeight);
    const th = Math.tan(15 * DEG);
    const hx = 1 - 2 * pad.side, hy = 1 - pad.top - pad.bottom;
    let dist = 1;
    for (let i = 0; i < 8; i++) {
      const p = [0, 1, 2].map((k) => box[(i >> k) & 1][k] - c[k]);
      const near = dot3(p, back);
      dist = Math.max(dist, Math.abs(dot3(p, right)) / (hx * th * aspect) + near, Math.abs(dot3(p, up)) / (hy * th) + near);
    }
    // sit the box in the middle of the clear part of the view
    const lift = (pad.bottom - pad.top) * dist * th;
    this.cam.target = c.map((v, k) => v - up[k] * lift);
    this.cam.dist = dist;
    this.radius = Math.hypot(box[1][0] - box[0][0], box[1][1] - box[0][1], box[1][2] - box[0][2]) / 2;
    this.dirty = true;
  }

  _eye() {
    const { target, az, el, dist } = this.cam;
    const ce = Math.cos(el * DEG);
    return [target[0] + dist * ce * Math.cos(az * DEG), target[1] + dist * ce * Math.sin(az * DEG), target[2] + dist * Math.sin(el * DEG)];
  }

  _render() {
    const gl = this.gl, cv = this.canvas;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const wpx = Math.max(1, Math.round(cv.clientWidth * dpr)), hpx = Math.max(1, Math.round(cv.clientHeight * dpr));
    if (cv.width !== wpx || cv.height !== hpx) { cv.width = wpx; cv.height = hpx; }
    gl.viewport(0, 0, wpx, hpx);
    gl.clearColor(0, 0, 0, 0);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);

    const { dist, target } = this.cam;
    const near = Math.max(1, dist - this.radius * 2.5) * 0.5, far = dist + this.radius * 4;
    gl.uniformMatrix4fv(this.loc.uProj, false, M.perspective(30, wpx / hpx, near, far));
    gl.uniformMatrix4fv(this.loc.uView, false, M.lookAt(this._eye(), target, [0, 0, 1]));

    const draw = (it) => {
      const mesh = this.meshes.get(it.mesh);
      if (!mesh) return;
      gl.bindBuffer(gl.ARRAY_BUFFER, mesh.buf);
      gl.vertexAttribPointer(this.loc.aPos, 3, gl.FLOAT, false, 24, 0);
      gl.vertexAttribPointer(this.loc.aNor, 3, gl.FLOAT, false, 24, 12);
      gl.uniformMatrix4fv(this.loc.uModel, false, it.m);
      gl.uniform3fv(this.loc.uColor, it.color);
      gl.uniform1f(this.loc.uAlpha, it.alpha === undefined ? 1 : it.alpha);
      gl.drawArrays(gl.TRIANGLES, 0, mesh.count);
    };
    gl.disable(gl.BLEND);
    gl.depthMask(true);
    for (const it of this.items) if (it.alpha === undefined || it.alpha >= 1) draw(it);
    gl.enable(gl.BLEND);
    gl.depthMask(false);
    for (const it of this.items) if (it.alpha !== undefined && it.alpha < 1) draw(it);
    gl.depthMask(true);
  }

  _controls() {
    const cv = this.canvas, cam = this.cam;
    const ptrs = new Map();
    let pinch = 0;
    const pan = (dx, dy) => {
      const k = (cam.dist * 2 * Math.tan(15 * DEG)) / Math.max(1, cv.clientHeight);
      const a = cam.az * DEG, e = cam.el * DEG;
      const right = [-Math.sin(a), Math.cos(a), 0];
      const up = [-Math.sin(e) * Math.cos(a), -Math.sin(e) * Math.sin(a), Math.cos(e)];
      for (let i = 0; i < 3; i++) cam.target[i] += (-dx * right[i] + dy * up[i]) * k;
    };
    cv.addEventListener('contextmenu', (e) => e.preventDefault());
    cv.addEventListener('pointerdown', (e) => {
      cv.setPointerCapture(e.pointerId);
      ptrs.set(e.pointerId, { x: e.clientX, y: e.clientY, button: e.button, shift: e.shiftKey });
      if (ptrs.size === 2) {
        const [a, b] = [...ptrs.values()];
        pinch = Math.hypot(a.x - b.x, a.y - b.y);
      }
    });
    cv.addEventListener('pointermove', (e) => {
      const p = ptrs.get(e.pointerId);
      if (!p) return;
      const dx = e.clientX - p.x, dy = e.clientY - p.y;
      p.x = e.clientX; p.y = e.clientY;
      if (ptrs.size === 2) {
        const [a, b] = [...ptrs.values()];
        const d = Math.hypot(a.x - b.x, a.y - b.y);
        if (pinch > 0 && d > 0) cam.dist *= pinch / d;
        pinch = d;
        pan(dx / 2, dy / 2);
      } else if (p.button === 2 || p.button === 1 || p.shift) {
        pan(dx, dy);
      } else {
        cam.az -= dx * 0.4;
        cam.el = Math.max(-89, Math.min(89, cam.el + dy * 0.4));
      }
      this.dirty = true;
    });
    const up = (e) => { ptrs.delete(e.pointerId); pinch = 0; };
    cv.addEventListener('pointerup', up);
    cv.addEventListener('pointercancel', up);
    cv.addEventListener('wheel', (e) => {
      e.preventDefault();
      cam.dist *= Math.exp(e.deltaY * (e.deltaMode === 1 ? 0.05 : 0.0015));
      this.dirty = true;
    }, { passive: false });
  }
}

// ---- meshes ------------------------------------------------------------------

// binary STL -> interleaved positions and flat normals, plus its bounding box
export function parseStl(bytes) {
  const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const n = dv.getUint32(80, true);
  const data = new Float32Array(n * 18);
  const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity];
  for (let i = 0; i < n; i++) {
    const o = 84 + i * 50 + 12;
    const p = [];
    for (let k = 0; k < 9; k++) p.push(dv.getFloat32(o + k * 4, true));
    const nrm = norm3(cross3([p[3] - p[0], p[4] - p[1], p[5] - p[2]], [p[6] - p[0], p[7] - p[1], p[8] - p[2]]));
    for (let v = 0; v < 3; v++) {
      const q = i * 18 + v * 6;
      for (let k = 0; k < 3; k++) {
        const c = p[v * 3 + k];
        data[q + k] = c;
        data[q + 3 + k] = nrm[k];
        if (c < lo[k]) lo[k] = c;
        if (c > hi[k]) hi[k] = c;
      }
    }
  }
  return { data, count: n * 3, box: [lo, hi] };
}

function fromTriangles(tris) {
  const data = new Float32Array(tris.length * 18);
  tris.forEach((t, i) => {
    const nrm = t.n || norm3(cross3(sub3(t.p[1], t.p[0]), sub3(t.p[2], t.p[0])));
    for (let v = 0; v < 3; v++) {
      data.set(t.p[v], i * 18 + v * 6);
      data.set(t.vn ? t.vn[v] : nrm, i * 18 + v * 6 + 3);
    }
  });
  return { data, count: tris.length * 3 };
}

// unit sphere, smooth shaded
export function sphereMesh(seg = 40) {
  const tris = [];
  const pt = (i, j) => {
    const th = (Math.PI * i) / (seg / 2), ph = (2 * Math.PI * j) / seg;
    return [Math.sin(th) * Math.cos(ph), Math.sin(th) * Math.sin(ph), Math.cos(th)];
  };
  for (let i = 0; i < seg / 2; i++) {
    for (let j = 0; j < seg; j++) {
      const a = pt(i, j), b = pt(i + 1, j), c = pt(i + 1, j + 1), d = pt(i, j + 1);
      tris.push({ p: [a, b, c], vn: [a, b, c] }, { p: [a, c, d], vn: [a, c, d] });
    }
  }
  return fromTriangles(tris);
}

// cylinder of diameter 1 and length 1 along Y, centred on the origin
export function cylinderMesh(seg = 16) {
  const tris = [];
  for (let j = 0; j < seg; j++) {
    const a0 = (2 * Math.PI * j) / seg, a1 = (2 * Math.PI * (j + 1)) / seg;
    const p0 = [0.5 * Math.cos(a0), 0, 0.5 * Math.sin(a0)], p1 = [0.5 * Math.cos(a1), 0, 0.5 * Math.sin(a1)];
    const n0 = [Math.cos(a0), 0, Math.sin(a0)], n1 = [Math.cos(a1), 0, Math.sin(a1)];
    const lo = (p) => [p[0], -0.5, p[2]], hi = (p) => [p[0], 0.5, p[2]];
    tris.push({ p: [lo(p0), hi(p0), hi(p1)], vn: [n0, n0, n1] }, { p: [lo(p0), hi(p1), lo(p1)], vn: [n0, n1, n1] });
    tris.push({ p: [[0, 0.5, 0], hi(p0), hi(p1)], n: [0, 1, 0] }, { p: [[0, -0.5, 0], lo(p1), lo(p0)], n: [0, -1, 0] });
  }
  return fromTriangles(tris);
}

// unit cube centred on the origin
export function boxMesh() {
  const tris = [];
  const faces = [[[1, 0, 0], [0, 1, 0], [0, 0, 1]], [[0, 1, 0], [0, 0, 1], [1, 0, 0]], [[0, 0, 1], [1, 0, 0], [0, 1, 0]]];
  for (const [n, u, v] of faces) {
    for (const s of [-1, 1]) {
      const c = (a, b) => [0, 1, 2].map((i) => 0.5 * (s * n[i] + a * u[i] + b * v[i]));
      const nn = n.map((x) => x * s);
      tris.push({ p: [c(-1, -1), c(1, -1), c(1, 1)], n: nn }, { p: [c(-1, -1), c(1, 1), c(-1, 1)], n: nn });
    }
  }
  return fromTriangles(tris);
}
