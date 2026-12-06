'use strict';
const fs = require('node:fs');
const path = require('node:path');

const wasmPath = path.join(__dirname, 'zig-out', 'bin', 'fuzzy_zig.wasm');
let instanceCache = null;

function getInstance() {
  if (instanceCache) return instanceCache;
  if (!fs.existsSync(wasmPath)) {
    throw new Error('zig-anything: missing compiled WASM at ' + wasmPath + ' (run `zig-anything build`)');
  }
  const mod = new WebAssembly.Module(fs.readFileSync(wasmPath));
  instanceCache = new WebAssembly.Instance(mod, {});
  return instanceCache;
}

function encodeLossless(val) {
  if (val === undefined) return { $undefined: true };
  if (typeof val === 'number') {
    if (Number.isNaN(val)) return { $num: 'NaN' };
    if (val === Infinity) return { $num: 'Infinity' };
    if (val === -Infinity) return { $num: '-Infinity' };
    if (Object.is(val, -0)) return { $num: '-0' };
    return val;
  }
  if (Array.isArray(val)) return val.map(encodeLossless);
  if (val && typeof val === 'object') {
    const out = {};
    for (const k of Object.keys(val)) out[k] = encodeLossless(val[k]);
    return out;
  }
  return val;
}

function decodeLossless(val) {
  if (val && typeof val === 'object' && !Array.isArray(val)) {
    const keys = Object.keys(val);
    if (keys.length === 1) {
      if (val.$undefined === true) return undefined;
      if (typeof val.$num === 'string') {
        if (val.$num === 'NaN') return NaN;
        if (val.$num === 'Infinity') return Infinity;
        if (val.$num === '-Infinity') return -Infinity;
        if (val.$num === '-0') return -0;
      }
      if (Array.isArray(val.$utf16)) return String.fromCharCode(...val.$utf16);
    }
    const out = {};
    for (const k of keys) out[k] = decodeLossless(val[k]);
    return out;
  }
  if (Array.isArray(val)) return val.map(decodeLossless);
  return val;
}

function makeError(typeName, message) {
  const map = { TypeError, RangeError, SyntaxError, URIError, ReferenceError, Error };
  const Ctor = map[typeName] || Error;
  const err = new Ctor(message || '');
  err.name = typeName || 'Error';
  return err;
}

function callZig(fnName, args) {
  const inst = getInstance();
  const exp = inst.exports;
  const enc = new TextEncoder();
  const dec = new TextDecoder();
  const fnBytes = enc.encode(fnName);
  const argsBytes = enc.encode(JSON.stringify(args.map(encodeLossless)));
  const fnPtr = exp.zig_anything_alloc(fnBytes.length);
  const argsPtr = exp.zig_anything_alloc(argsBytes.length);
  const outLenPtr = exp.zig_anything_alloc(4);
  try {
    new Uint8Array(exp.memory.buffer, fnPtr, fnBytes.length).set(fnBytes);
    new Uint8Array(exp.memory.buffer, argsPtr, argsBytes.length).set(argsBytes);
    const outPtr = exp.zig_anything_call(fnPtr, fnBytes.length, argsPtr, argsBytes.length, outLenPtr);
    const outLen = new DataView(exp.memory.buffer).getUint32(outLenPtr, true);
    const outBytes = new Uint8Array(exp.memory.buffer, outPtr, outLen);
    const payload = JSON.parse(dec.decode(outBytes));
    exp.zig_anything_free(outPtr, outLen);
    if (payload.stdout) process.stdout.write(payload.stdout);
    if (payload.err) throw makeError(payload.err.type, payload.err.message);
    return decodeLossless(payload.ok);
  } finally {
    exp.zig_anything_free(fnPtr, fnBytes.length);
    exp.zig_anything_free(argsPtr, argsBytes.length);
    exp.zig_anything_free(outLenPtr, 4);
  }
}
function fuzzyScore(...args) { return callZig('fuzzyScore', args); }
class FuzzyScoreBatch {
  constructor(items) { this.items = Array.from(items); }
  run(...rest) { return this.items.map((item) => fuzzyScore(item, ...rest)); }
  rank(...args) {
    const minScore = args.length > 0 ? args[args.length - 1] : 0;
    const rest = args.slice(0, -1);
    const scored = [];
    for (let i = 0; i < this.items.length; i++) {
      const s = fuzzyScore(...rest, this.items[i]);
      if (s >= minScore) scored.push([i, s]);
    }
    scored.sort((a, b) => (b[1] - a[1]) || (a[0] - b[0]));
    return Uint32Array.from(scored, (p) => p[0]);
  }
}
module.exports = { fuzzyScore, FuzzyScoreBatch };
