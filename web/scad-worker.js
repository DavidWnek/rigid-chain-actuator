// Runs OpenSCAD (WebAssembly) off the main thread.  One fresh instance per job:
// an OpenSCAD process is not meant to be asked twice.

import OpenSCAD from './vendor/openscad/openscad.js';

let wasmModule = null;   // compiled once on the page and handed to every worker
let files = {};          // the .scad sources, path -> text

self.onmessage = async (ev) => {
  const msg = ev.data;
  if (msg.type === 'init') {
    wasmModule = msg.module;
    files = msg.files;
    return;
  }
  if (msg.type !== 'run') return;

  const log = [];
  try {
    const inst = await OpenSCAD({
      noInitialRun: true,
      print: (t) => log.push(t),
      printErr: (t) => log.push(t),
      instantiateWasm(imports, done) {
        WebAssembly.instantiate(wasmModule, imports).then((instance) => done(instance, wasmModule));
        return {};
      },
    });
    inst.FS.mkdir('/zc');
    inst.FS.mkdir('/zc/lib');
    for (const [path, text] of Object.entries(files)) inst.FS.writeFile('/zc/' + path, text);

    let code = 0;
    try {
      code = inst.callMain(msg.args);
    } catch (e) {
      if (e && e.name === 'ExitStatus') code = e.status;
      else throw e;
    }
    let data = null;
    try { data = inst.FS.readFile(msg.out); } catch (e) { data = null; }
    self.postMessage({ type: 'done', id: msg.id, code, log, data }, data ? [data.buffer] : []);
  } catch (e) {
    log.push(String((e && e.message) || e));
    self.postMessage({ type: 'done', id: msg.id, code: -1, log, data: null });
  }
};
