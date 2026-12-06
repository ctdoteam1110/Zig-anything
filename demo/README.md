# Demos (`zig-anything`)

Three end-to-end verified ports generated, recorded, diffed, gated (`14/14 PASS`), and reported using `./zig-out/bin/zig-anything`:

| Demo | Source Language | Bridge | Recorded Cases | Gate | Report Card |
| --- | --- | --- | ---: | --- | --- |
| [`demo/fuzzy-zig`](./fuzzy-zig/) | TypeScript (`fuzzy.ts`) | `wasm32-freestanding` + `index.cjs` | 40 + 50 held-out | `14/14 PASS` | [`card.svg`](./fuzzy-zig/zig/fuzzy-zig/report/card.svg) |
| [`demo/colorsys-zig`](./colorsys-zig/) | Python (`colorsys_demo.py`) | Host DLL/SO + `ctypes` | 80 + 100 held-out | `14/14 PASS` | [`card.svg`](./colorsys-zig/zig/colorsys_demo-zig/report/card.svg) |
| [`demo/c-math-zig`](./c-math-zig/) | C (`vec_math.c`) | Direct C ABI (`zig cc`) | 80 + 100 held-out | `14/14 PASS` | [`card.svg`](./c-math-zig/zig/vec_math-zig/report/card.svg) |

Reproduce any demo:

```sh
./zig-out/bin/zig-anything gate demo/fuzzy-zig/zig/fuzzy-zig
./zig-out/bin/zig-anything gate demo/colorsys-zig/zig/colorsys_demo-zig
./zig-out/bin/zig-anything gate demo/c-math-zig/zig/vec_math-zig
```
