#!/usr/bin/env node
'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const ext = process.platform === 'win32' ? '.exe' : '';
const candidates = [
  path.join(__dirname, `zig-anything${ext}`),
  path.join(__dirname, '..', '..', '..', 'zig-out', 'bin', `zig-anything${ext}`),
];

let bin = candidates.find((p) => fs.existsSync(p));
if (!bin) {
  // Fall back to zig-anything on PATH, excluding ourselves
  bin = `zig-anything${ext}`;
}

const res = spawnSync(bin, process.argv.slice(2), { stdio: 'inherit' });
if (res.error) {
  console.error(`zig-anything binary not found (${res.error.message}). Build with \`zig build -Doptimize=ReleaseFast\`.`);
  process.exit(1);
}
process.exit(res.status == null ? 1 : res.status);
