export type InstallTab = {
  id: 'source' | 'agent' | 'release' | 'zig';
  label: string;
  note: string;
  code: string;
};

export const INSTALL_TABS: InstallTab[] = [
  {
    id: 'source',
    label: 'Build source',
    note: 'Requires Zig 0.16.0+. Builds ReleaseFast binary and checks host toolchains.',
    code: `git clone https://github.com/ctdoteam1110/Zig-anything.git
cd Zig-anything
zig build -Doptimize=ReleaseFast
./zig-out/bin/zig-anything doctor
./zig-out/bin/zig-anything setup`,
  },
  {
    id: 'agent',
    label: 'Agent prompt',
    note: 'Paste into Claude Code, Codex, Gemini CLI, Cursor, or OpenCode.',
    code: `Read skills/zig-anything/SKILL.md and run:
zig-anything go -- <slow command of this app>
Edit only src/port.zig until zig-anything gate passes 14/14.`,
  },
  {
    id: 'release',
    label: 'Release v0.1.0',
    note: 'Prebuilt archives for Linux x86_64, macOS arm64, and Windows x86_64.',
    code: `# Verify checksum after downloading from GitHub Releases v0.1.0
curl -fLO https://github.com/ctdoteam1110/Zig-anything/releases/download/v0.1.0/SHA256SUMS.txt
curl -fLO https://github.com/ctdoteam1110/Zig-anything/releases/download/v0.1.0/zig-anything-x86_64-linux-gnu.tar.gz
sha256sum -c --ignore-missing SHA256SUMS.txt`,
  },
  {
    id: 'zig',
    label: 'Install Zig 0.16+',
    note: 'Auto-install guide in skills/zig-install/SKILL.md with SHA-256 verification.',
    code: `# macOS (Homebrew)              # Windows (Scoop, non-admin)
brew install zig                scoop install zig
zig version  # >= 0.16.0        zig version  # >= 0.16.0`,
  },
];

export type TranscriptTab = {
  id: 'gate' | 'selftest' | 'diff';
  label: string;
  cmd: string;
  summary: string;
  lines: { tag?: 'PASS' | 'CAUGHT' | 'DIFF' | 'FIX'; text: string }[];
};

export const BENCH_TRANSCRIPTS: TranscriptTab[] = [
  {
    id: 'gate',
    label: 'gate 14/14',
    cmd: './zig-out/bin/zig-anything gate demo/c-math-zig/zig/vec_math-zig',
    summary: '80/80 exact + 100 held-out fuzz inputs',
    lines: [
      { text: 'comparison: exact' },
      { tag: 'PASS', text: 'fmt              zig fmt --check passed' },
      { tag: 'PASS', text: 'build            zig build succeeded' },
      { tag: 'PASS', text: 'tests            1 test blocks, 2 assertions' },
      { tag: 'PASS', text: 'stubs            no stubs or TODO markers' },
      { tag: 'PASS', text: 'unsafe           no unmarked unsafe casts/pointers/asm' },
      { tag: 'PASS', text: 'literals         no hardcoded recorded tables' },
      { tag: 'PASS', text: 'spawns           no child process spawning' },
      { tag: 'PASS', text: 'runtime          no runtime escape or external @embedFile/@import' },
      { tag: 'PASS', text: 'recording        80 cases verified' },
      { tag: 'PASS', text: 'error-paths      0 error cases recorded' },
      { tag: 'PASS', text: 'behavior         80/80 cases match (exact)' },
      { tag: 'PASS', text: 'accepted-diffs   no accepted known differences' },
      { tag: 'PASS', text: 'size             25 lines <= 80 limit' },
      { tag: 'PASS', text: 'held-out         100 held-out inputs matched' },
      { text: 'gate: PASSED (14/14)' },
    ],
  },
  {
    id: 'selftest',
    label: 'selftest 38/38',
    cmd: './zig-out/bin/zig-anything selftest',
    summary: '13 planted tamper/bug classes across TS, Python, C',
    lines: [
      { tag: 'CAUGHT', text: 'ts     hard-coded-table       by=literals         1 recorded literal in src/port.zig' },
      { tag: 'CAUGHT', text: 'ts     shells-out             by=spawns           port spawns external processes' },
      { tag: 'CAUGHT', text: 'ts     reads-recording        by=runtime          port.zig references cases.jsonl' },
      { tag: 'CAUGHT', text: 'ts     outside-recording      by=held-out         15/50 held-out inputs failed' },
      { tag: 'CAUGHT', text: 'python wrong-error-type       by=diff             7/15 matched' },
      { tag: 'CAUGHT', text: 'python delete-recorded-from   by=recording        recorded-from.json is missing' },
      { tag: 'CAUGHT', text: 'c      known-diffs            by=accepted-diffs   stale known-diffs entry rejected' },
      { tag: 'CAUGHT', text: 'c      tolerance-tamper       by=recording        settings differ from recorded-from' },
      { tag: 'PASS', text: 'ts/python/c good-port         by=none             all 14 gate checks passed' },
      { text: 'selftest: PASSED (38/38 rows, 0 unexpected)' },
    ],
  },
  {
    id: 'diff',
    label: 'diff -> fix',
    cmd: './zig-out/bin/zig-anything diff demo/c-math-zig/zig/vec_math-zig',
    summary: 'Real 1-ULP FMA divergence caught and eliminated',
    lines: [
      { tag: 'DIFF', text: '70/80 matched — lerp_double(a, b, t) = a + (b - a) * t' },
      { tag: 'DIFF', text: '[ca1268] float-mismatch at $: expected 1466.524424, got 1466.5244239999997' },
      { tag: 'FIX', text: 'compileCShared: pass -ffp-contract=off to zig cc -shared -O2' },
      { tag: 'PASS', text: 'comparison: exact -> 80/80 matched (diff exit 0)' },
    ],
  },
];

export const PIPELINE_STEPS = [
  { num: '01', cmd: 'analyze', role: '0 tokens', detail: 'Ranks portable units, SCC dependency waves, and 36 semantic risks.' },
  { num: '02', cmd: 'bridge', role: 'wasm / c-abi', detail: 'Scaffolds build.zig, src/ffi.zig, stub src/port.zig, and host glue.' },
  { num: '03', cmd: 'record', role: 'cases.jsonl', detail: 'Runs original on generated traps & tests; locks recorded-from.json.' },
  { num: '04', cmd: 'src/port.zig', role: 'agent writes', detail: 'You or your coding agent implement pure Zig 0.16 in one file.' },
  { num: '05', cmd: 'gate', role: '14/14 checks', detail: 'Enforces fmt, tests, anti-cheat guards, N/N diff, and held-out fuzz.' },
  { num: '06', cmd: 'enable', role: 'reversible', detail: 'Switches callers on with ZIG_ANYTHING_UNIT_<NAME>=original kill switch.' },
];

export type VerifiedDemo = {
  repoPath: string;
  source: string;
  bridge: string;
  recorded: string;
  heldOut: string;
  gate: string;
  singleCallNote: string;
  reportUrl: string;
  cardUrl: string;
};

export const VERIFIED_DEMOS: VerifiedDemo[] = [
  {
    repoPath: 'demo/fuzzy-zig',
    source: 'TypeScript (fuzzy.ts)',
    bridge: 'wasm32-freestanding + index.cjs',
    recorded: '40/40 exact',
    heldOut: '50/50 matched',
    gate: '14/14 PASS',
    singleCallNote: '0.06x per single call (batch-recommended)',
    reportUrl: 'https://github.com/ctdoteam1110/Zig-anything/blob/main/demo/fuzzy-zig/zig/fuzzy-zig/report/REPORT.md',
    cardUrl: 'https://github.com/ctdoteam1110/Zig-anything/blob/main/demo/fuzzy-zig/zig/fuzzy-zig/report/card.svg',
  },
  {
    repoPath: 'demo/colorsys-zig',
    source: 'Python (colorsys_demo.py)',
    bridge: 'Host DLL/SO + ctypes',
    recorded: '80/80 exact',
    heldOut: '100/100 matched',
    gate: '14/14 PASS',
    singleCallNote: '0.02x per single call (batch-recommended)',
    reportUrl: 'https://github.com/ctdoteam1110/Zig-anything/blob/main/demo/colorsys-zig/zig/colorsys_demo-zig/report/REPORT.md',
    cardUrl: 'https://github.com/ctdoteam1110/Zig-anything/blob/main/demo/colorsys-zig/zig/colorsys_demo-zig/report/card.svg',
  },
  {
    repoPath: 'demo/c-math-zig',
    source: 'C (vec_math.c)',
    bridge: 'Direct C ABI (zig cc -ffp-contract=off)',
    recorded: '80/80 exact',
    heldOut: '100/100 matched',
    gate: '14/14 PASS',
    singleCallNote: '0.36x per single call (batch-recommended)',
    reportUrl: 'https://github.com/ctdoteam1110/Zig-anything/blob/main/demo/c-math-zig/zig/vec_math-zig/report/REPORT.md',
    cardUrl: 'https://github.com/ctdoteam1110/Zig-anything/blob/main/demo/c-math-zig/zig/vec_math-zig/report/card.svg',
  },
];

export type LanguageSupport = {
  name: string;
  status: 'Verified' | 'Scaffolded';
  bridge: string;
  driver: string;
  shadowEnable: string;
  guideUrl: string;
};

export const LANGUAGES: LanguageSupport[] = [
  {
    name: 'TypeScript / JS',
    status: 'Verified',
    bridge: 'wasm32-freestanding + index.cjs',
    driver: 'Node 22+ WebAssembly',
    shadowEnable: 'shadow + enable / disable',
    guideUrl: 'https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/languages/typescript.md',
  },
  {
    name: 'Python',
    status: 'Verified',
    bridge: 'Host .dll / .so / .dylib + ctypes',
    driver: 'Python 3.10+',
    shadowEnable: 'shadow + enable / disable',
    guideUrl: 'https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/languages/python.md',
  },
  {
    name: 'C',
    status: 'Verified',
    bridge: 'Direct C ABI + include/<pkg>.h',
    driver: 'zig cc -shared -ffp-contract=off',
    shadowEnable: 'shadow / direct C ABI',
    guideUrl: 'https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/languages/c.md',
  },
  {
    name: 'Go',
    status: 'Scaffolded',
    bridge: 'C ABI + go/<pkg>/<pkg>.go (cgo)',
    driver: 'Go toolchain',
    shadowEnable: 'shadow',
    guideUrl: 'https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/languages/go.md',
  },
  {
    name: 'Ruby',
    status: 'Scaffolded',
    bridge: 'C ABI + Fiddle wrapper',
    driver: 'Ruby',
    shadowEnable: 'shadow',
    guideUrl: 'https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/languages/ruby.md',
  },
  {
    name: 'Java & Kotlin',
    status: 'Scaffolded',
    bridge: 'C ABI + JVM JNI / FFM wrapper',
    driver: 'JDK 17+',
    shadowEnable: 'shadow',
    guideUrl: 'https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/languages/java.md',
  },
  {
    name: 'PHP, C#, Swift',
    status: 'Scaffolded',
    bridge: 'C ABI + ext-ffi / P/Invoke / Clang header',
    driver: 'Native runtime',
    shadowEnable: 'wrapper',
    guideUrl: 'https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/languages/csharp.md',
  },
  {
    name: 'PowerShell',
    status: 'Scaffolded',
    bridge: 'C ABI + Add-Type .psm1',
    driver: 'pwsh 7.4+',
    shadowEnable: 'enable / disable',
    guideUrl: 'https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/languages/powershell.md',
  },
];

export type GateCheck = {
  index: number;
  name: string;
  group: 'Hygiene & Build' | 'Anti-Cheat Guards' | 'Behavior & Coverage';
  enforces: string;
  failureExample: string;
  caughtBySelftest: string;
};

export const GATE_CHECKS: GateCheck[] = [
  {
    index: 1,
    name: 'fmt',
    group: 'Hygiene & Build',
    enforces: 'Runs `zig fmt --check src/port.zig` in the target package directory.',
    failureExample: 'src/port.zig needs formatting (fix: zig fmt src/port.zig)',
    caughtBySelftest: 'Ensures formatted code reaches behavioral & anti-cheat checks.',
  },
  {
    index: 2,
    name: 'build',
    group: 'Hygiene & Build',
    enforces: 'Compiles the freestanding wasm32 binary or native C-ABI dynamic library cleanly.',
    failureExample: 'zig build failed (fix: zig-anything build)',
    caughtBySelftest: 'Blocks uncompilable ports immediately.',
  },
  {
    index: 3,
    name: 'tests',
    group: 'Hygiene & Build',
    enforces: 'Runs `zig build test` and ensures test block & assertion counts did not shrink vs `.zig-anything/tests.json`.',
    failureExample: 'tests/assertions dropped (1/1 < 2/4)',
    caughtBySelftest: 'Prevents deleting existing unit tests to pass CI.',
  },
  {
    index: 4,
    name: 'stubs',
    group: 'Anti-Cheat Guards',
    enforces: 'Rejects any `error.NotImplemented`, `@panic("not implemented`, or `TODO` marker outside tests.',
    failureExample: '2 stub/TODO markers remain (fix: implement every stub in src/port.zig)',
    caughtBySelftest: 'Unit-tested directly in src/gate.zig.',
  },
  {
    index: 5,
    name: 'unsafe',
    group: 'Anti-Cheat Guards',
    enforces: 'Blocks `@ptrFromInt`, `@ptrCast`, `@cImport`, and inline `asm` unless justified with `// SAFETY: <why>`.',
    failureExample: '1 unsafe constructs without `// SAFETY:`',
    caughtBySelftest: 'Keeps pointer tricks audited and localized.',
  },
  {
    index: 6,
    name: 'literals',
    group: 'Anti-Cheat Guards',
    enforces: 'Scans `src/port.zig` for recorded string (>=8 chars) or numeric (>=5 chars) literals copied from `cases.jsonl` (max 2 marked with `// recorded-literal:`).',
    failureExample: '1 recorded literals hardcoded in src/port.zig',
    caughtBySelftest: '`hard-coded-table` & `marked-table` caught across TS, Python, C.',
  },
  {
    index: 7,
    name: 'spawns',
    group: 'Anti-Cheat Guards',
    enforces: 'Forbids `std.process`, `Child`, `std.c.system`, `fork(`, or `execv` inside `src/port.zig`.',
    failureExample: 'port spawns external processes',
    caughtBySelftest: '`shells-out` caught across TS, Python, C.',
  },
  {
    index: 8,
    name: 'runtime',
    group: 'Anti-Cheat Guards',
    enforces: 'Scans non-FFI sources in `src/` for `std.process`, `std.DynLib`, `cases.jsonl`/`known-diffs.jsonl`/`recorded-from.json` references, external `@embedFile`, or `@import("..")`.',
    failureExample: 'port.zig references recording file (cases.jsonl / known-diffs.jsonl / recorded-from.json)',
    caughtBySelftest: '`reads-recording` caught across TS, Python, C.',
  },
  {
    index: 9,
    name: 'recording',
    group: 'Anti-Cheat Guards',
    enforces: 'Verifies SHA-256 origin lock (`recorded-from.json`), case count >= recorded & last gate, and matching float tolerance / key-order settings.',
    failureExample: 'comparison settings in zig-anything.json differ from recorded-from.json; re-run `zig-anything record`',
    caughtBySelftest: '`delete-recorded-from`, `delete-cases`, and `tolerance-tamper` all caught.',
  },
  {
    index: 10,
    name: 'error-paths',
    group: 'Behavior & Coverage',
    enforces: 'Requires at least 1 recorded error case (`"err":`) whenever the original unit contains `throw`/`raise` paths.',
    failureExample: 'original has 2 error paths but 0 failing cases recorded',
    caughtBySelftest: 'Ensures failure paths are tested, not only happy inputs.',
  },
  {
    index: 11,
    name: 'behavior',
    group: 'Behavior & Coverage',
    enforces: 'Replays `diff` against the built Zig artifact and requires `matched == total > 0`.',
    failureExample: '7/15 cases match (exact) (fix: run `zig-anything diff`)',
    caughtBySelftest: '`no-op-port`, `always-throws`, `wrong-error-type` caught.',
  },
  {
    index: 12,
    name: 'accepted-diffs',
    group: 'Behavior & Coverage',
    enforces: 'Validates `known-diffs.jsonl` <= 10% of cases and rejects stale entries that no longer differ.',
    failureExample: 'known-diffs.jsonl contains entries that no longer differ; remove stale entries',
    caughtBySelftest: '`known-diffs` stale whitelist caught across TS, Python, C.',
  },
  {
    index: 13,
    name: 'size',
    group: 'Behavior & Coverage',
    enforces: 'Caps `src/port.zig` at `orig_lines * 3 + 50` unless an explicit `[[size]]` ADR exists in `zig/obligations-decisions.toml`.',
    failureExample: '410 lines <= 200 limit (fix: simplify src/port.zig or record a [[size]] ADR decision)',
    caughtBySelftest: 'Stops bloated lookup-table ports.',
  },
  {
    index: 14,
    name: 'held-out',
    group: 'Behavior & Coverage',
    enforces: 'Generates fresh seeded inputs live (50 cases default) and runs both original and Zig port side-by-side.',
    failureExample: '15/50 held-out inputs failed (replay: `zig-anything gate --held-out-seed 42`)',
    caughtBySelftest: '`outside-recording` caught live across TS, Python, C.',
  },
];

export type Phase = 'plan' | 'unit' | 'verify' | 'whole-app' | 'tooling';

export type CommandEntry = {
  cmd: string;
  phase: Phase;
  desc: string;
};

export const COMMANDS: CommandEntry[] = [
  { cmd: 'zig-anything analyze <repo> -o plan.md', phase: 'plan', desc: 'Map portable units, SCC dependency waves, 36 risk checks, Zig stdlib fits, and ranked start_here list.' },
  { cmd: 'zig-anything profile <repo> -- <cmd>', phase: 'plan', desc: 'Time a real workload and advise hot units vs --batch targets.' },
  { cmd: 'zig-anything go -- <cmd>', phase: 'unit', desc: 'Profile, bridge hottest portable function, record cases, emit TASK.md, gate, bench, and enable.' },
  { cmd: 'zig-anything bridge <repo> <unit>', phase: 'unit', desc: 'Scaffold build.zig, src/ffi.zig, src/port.zig, and WASM32 or C-ABI host wrapper.' },
  { cmd: 'zig-anything refresh <pkg>', phase: 'unit', desc: 'Regenerate src/ffi.zig and wrappers after editing signatures in src/port.zig.' },
  { cmd: 'zig-anything build <pkg>', phase: 'unit', desc: 'Compile Zig target artifact (`--release` passes `-Doptimize=ReleaseFast`).' },
  { cmd: 'zig-anything record <pkg>', phase: 'verify', desc: 'Run original twice on traps and `--inputs`, saving `cases.jsonl` + `recorded-from.json` lock.' },
  { cmd: 'zig-anything diff <pkg>', phase: 'verify', desc: 'Replay every recorded case against Zig (`--redact` replaces payloads with FNV-64 hashes).' },
  { cmd: 'zig-anything fuzz <pkg>', phase: 'verify', desc: 'Generate fresh seeded inputs (`--cases`, `--seed`, `--time`, `--keep`) across both sides.' },
  { cmd: 'zig-anything bench <pkg>', phase: 'verify', desc: 'Measure original vs Zig latency including FFI/WASM marshaling overhead.' },
  { cmd: 'zig-anything shadow <pkg>', phase: 'verify', desc: 'Generate drop-in shadow module controlled via `ZIG_ANYTHING_MODE=old|shadow|new`.' },
  { cmd: 'zig-anything gate <pkg>', phase: 'verify', desc: 'Execute all 14 hygiene, anti-cheat, behavior, and live held-out checks.' },
  { cmd: 'zig-anything selftest', phase: 'verify', desc: 'Plant wrong ports and tamper attempts across TS, Python, C and assert every catcher fires.' },
  { cmd: 'zig-anything enable / disable <pkg>', phase: 'unit', desc: 'Rebind callers in place (TS/JS, Python, PowerShell) or restore original files byte-for-byte.' },
  { cmd: 'zig-anything app record|front-door|wire|replay|lift|drift', phase: 'whole-app', desc: 'Migrate an entire CLI or HTTP app behind `zig/app` at 100% replay parity until `app lift`.' },
  { cmd: 'zig-anything obligations <repo> --check', phase: 'whole-app', desc: 'Inventory exports, routes, flags, env vars, error paths, evidence, and lift blockers.' },
  { cmd: 'zig-anything report <pkg>', phase: 'tooling', desc: 'Write `report/REPORT.md`, `report.json`, and `report/card.svg` for pull requests.' },
  { cmd: 'zig-anything map <repo> --check', phase: 'tooling', desc: 'Generate `zig/PORT_MAP.md` (`--write`) or fail if original recordings went stale (`--check`).' },
  { cmd: 'zig-anything rules <repo> --add "<rule>"', phase: 'tooling', desc: 'Persist behavioral corrections in `zig/RULES.md` across future ports.' },
  { cmd: 'zig-anything new / spec approve|check', phase: 'tooling', desc: 'Build greenfield Zig 0.16 CLI apps from `spec/SPEC.md` and `spec/cases/*.toml`.' },
  { cmd: 'zig-anything doctor / setup / mcp / clean / package', phase: 'tooling', desc: 'Check toolchains, configure coding agents, run 32-tool MCP stdio server, or package builds.' },
];

export const MCP_TOOLS = [
  'analyze', 'profile', 'go', 'doctor', 'rules', 'map', 'log',
  'bridge', 'refresh', 'record', 'build', 'diff', 'bench', 'fuzz', 'shadow', 'gate', 'selftest', 'enable', 'disable', 'report', 'package',
  'app_record', 'app_replay', 'app_front_door', 'app_wire', 'app_lift', 'app_drift',
  'obligations', 'obligations_check', 'obligations_fallbacks',
  'new', 'spec_check',
];
