import { useMemo, useState } from 'react';

type CommandEntry = {
  cmd: string;
  phase: 'plan' | 'unit' | 'verify' | 'whole-app' | 'tooling';
  desc: string;
};

const COMMANDS: CommandEntry[] = [
  { cmd: 'zig-anything analyze <repo>', phase: 'plan', desc: 'Map units, SCC dependency waves, 36 semantic risks, Zig stdlib/package fits, and ranked start_here list.' },
  { cmd: 'zig-anything profile <repo> -- <cmd>', phase: 'plan', desc: 'Time a real workload and advise which hot functions to batch or port.' },
  { cmd: 'zig-anything go -- <cmd>', phase: 'unit', desc: 'End-to-end hot-path loop: profile, bridge, record, write TASK.md, gate, bench, and enable.' },
  { cmd: 'zig-anything bridge <repo> <unit>', phase: 'unit', desc: 'Scaffold build.zig, src/ffi.zig, src/port.zig, and WASM / C-ABI host wrappers.' },
  { cmd: 'zig-anything refresh <pkg>', phase: 'unit', desc: 'Regenerate src/ffi.zig and wrappers after changing signatures in src/port.zig.' },
  { cmd: 'zig-anything record <pkg>', phase: 'verify', desc: 'Run original twice on traps and --inputs, capturing lossless return, throw, stdout, args_after, and fingerprints.' },
  { cmd: 'zig-anything build <pkg>', phase: 'unit', desc: 'Compile Zig artifact (wasm32-freestanding or host dynamic library).' },
  { cmd: 'zig-anything diff <pkg>', phase: 'verify', desc: 'Replay every recorded case against compiled Zig port and group mismatches with stable FNV-1a IDs.' },
  { cmd: 'zig-anything fuzz <pkg>', phase: 'verify', desc: 'Generate fresh seeded inputs or run --generator across both original and Zig port.' },
  { cmd: 'zig-anything bench <pkg>', phase: 'verify', desc: 'Benchmark original vs Zig port including bridge overhead.' },
  { cmd: 'zig-anything shadow <pkg>', phase: 'verify', desc: 'Generate side-by-side shadow wrapper controlled by ZIG_ANYTHING_MODE=old|shadow|new.' },
  { cmd: 'zig-anything gate <pkg>', phase: 'verify', desc: 'Run all 14 definition-of-done and anti-cheat checks (fmt, tests, stubs, unsafe, literals, spawns, runtime, held-out).' },
  { cmd: 'zig-anything selftest', phase: 'verify', desc: 'Plant wrong Zig ports and recording tampers across TS, Python, and C and assert diff/gate refuse each.' },
  { cmd: 'zig-anything enable / disable <pkg>', phase: 'unit', desc: 'Rebind callers in place (TS/JS, Python, PowerShell) or restore source files byte-for-byte.' },
  { cmd: 'zig-anything report <pkg>', phase: 'tooling', desc: 'Emit report/REPORT.md, report/report.json, and report/card.svg.' },
  { cmd: 'zig-anything map <repo>', phase: 'tooling', desc: 'Write zig/PORT_MAP.md (--write) or verify recordings are fresh and untampered (--check).' },
  { cmd: 'zig-anything app record|front-door|wire|replay|lift|drift', phase: 'whole-app', desc: 'Incrementally migrate an entire CLI or HTTP server behind zig/app until lift.' },
  { cmd: 'zig-anything obligations <repo>', phase: 'whole-app', desc: 'Inventory exports, commands, flags, routes, env vars, error paths, evidence, waive/attest, and standing.' },
  { cmd: 'zig-anything new / spec approve|check', phase: 'tooling', desc: 'Start a brand-new Zig 0.16 CLI app spec-first and verify against user-approved cases.' },
  { cmd: 'zig-anything doctor / setup / mcp', phase: 'tooling', desc: 'Diagnose toolchains, configure Claude/Codex/Cursor/Gemini/OpenCode, and serve MCP over stdio.' },
];

const LANGUAGES = [
  { name: 'TypeScript / JS', bridge: 'wasm32-freestanding + index.cjs', driver: 'Node.js WebAssembly', shadow: 'Yes', enable: 'Yes' },
  { name: 'Python', bridge: 'Host DLL/SO + ctypes', driver: 'Python 3', shadow: 'Yes', enable: 'Yes' },
  { name: 'C', bridge: 'Direct C ABI + include/<pkg>.h', driver: 'zig cc -shared + ctypes', shadow: 'Yes', enable: 'No' },
  { name: 'Go', bridge: 'C ABI + go/<pkg>.go (cgo)', driver: 'Go / ctypes', shadow: 'Yes', enable: 'No' },
  { name: 'Ruby', bridge: 'C ABI + Fiddle wrapper', driver: 'Ruby', shadow: 'Yes', enable: 'No' },
  { name: 'Java / Kotlin', bridge: 'C ABI + JVM wrapper', driver: 'JDK', shadow: 'Yes', enable: 'No' },
  { name: 'PHP / C# / Swift', bridge: 'C ABI + host wrapper', driver: 'Native runtime', shadow: 'No', enable: 'No' },
  { name: 'PowerShell', bridge: 'C ABI + P/Invoke .ps1', driver: 'pwsh', shadow: 'No', enable: 'Yes' },
];

const GATE_CHECKS = [
  ['fmt', 'zig fmt --check src/port.zig passes cleanly'],
  ['build', 'zig build compiles WASM or dynamic library without error'],
  ['tests', 'zig build test passes & test/assertion counts do not regress'],
  ['stubs', 'Zero error.NotImplemented, TODO, or placeholder @panic calls'],
  ['unsafe', 'No @ptrCast, @ptrFromInt, asm, or @cImport without // SAFETY:'],
  ['literals', 'Blocks hardcoded tables matching recorded cases (max 2 marked)'],
  ['spawns', 'Forbids child process spawning from pure ports'],
  ['runtime', 'Blocks @embedFile on recordings/originals or DynLib escapes'],
  ['recording', 'Fail-closed FNV-1a verification of recorded-from.json and cases.jsonl'],
  ['error-paths', 'Recorded error cases cover original throw/raise paths'],
  ['behavior', '100% diff match against all recorded cases'],
  ['accepted-diffs', 'Validates known-diffs.jsonl entries and thresholds'],
  ['size', 'Port line count <= 3x original + 50 (or explicit ADR decision)'],
  ['held-out', 'Fresh seeded inputs compared live between original and Zig'],
];

export default function App() {
  const [phase, setPhase] = useState<'all' | CommandEntry['phase']>('all');
  const [query, setQuery] = useState('');
  const [copied, setCopied] = useState(false);

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    return COMMANDS.filter((c) => {
      if (phase !== 'all' && c.phase !== phase) return false;
      if (!q) return true;
      return c.cmd.toLowerCase().includes(q) || c.desc.toLowerCase().includes(q);
    });
  }, [phase, query]);

  const copyQuickstart = () => {
    navigator.clipboard?.writeText('zig build -Doptimize=ReleaseFast && ./zig-out/bin/zig-anything doctor');
    setCopied(true);
    setTimeout(() => setCopied(false), 1800);
  };

  return (
    <div className="min-h-screen bg-[#090d13] text-slate-100">
      <header className="border-b border-slate-800/80 bg-[#0d1117]/90 backdrop-blur sticky top-0 z-20">
        <div className="max-w-6xl mx-auto px-6 py-4 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <img src="./logo.svg" alt="Zig Anything logo" className="w-8 h-8" />
            <span className="font-mono font-bold text-lg tracking-tight">
              zig<span className="text-[#f7a41d]">-anything</span>
            </span>
            <span className="text-xs font-mono px-2 py-0.5 rounded bg-amber-500/10 text-[#f7a41d] border border-amber-500/30">
              Zig 0.16.0
            </span>
          </div>
          <nav className="hidden md:flex items-center gap-6 text-sm text-slate-300">
            <a href="#loop" className="hover:text-[#f7a41d]">The Loop</a>
            <a href="#demos" className="hover:text-[#f7a41d]">Demos</a>
            <a href="#languages" className="hover:text-[#f7a41d]">Languages</a>
            <a href="#commands" className="hover:text-[#f7a41d]">Commands</a>
            <a href="#gate" className="hover:text-[#f7a41d]">14-Point Gate</a>
            <a
              href="https://github.com/ctdoteam1110/Zig-anything"
              target="_blank"
              rel="noreferrer"
              className="px-3 py-1.5 rounded-lg bg-slate-800 hover:bg-slate-700 text-slate-100 font-medium"
            >
              GitHub
            </a>
          </nav>
        </div>
      </header>

      <main className="max-w-6xl mx-auto px-6 py-16 space-y-24">
        {/* Hero */}
        <section className="text-center space-y-6">
          <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-slate-900 border border-slate-800 text-xs font-mono text-slate-300">
            <span className="w-2 h-2 rounded-full bg-emerald-400" />
            Pure Zig 0.16.0 · Zero Cargo · Zero Telemetry · MIT
          </div>
          <h1 className="text-4xl md:text-6xl font-bold tracking-tight">
            Port your app to <span className="text-[#f7a41d]">Zig</span>,<br />
            verified at every step.
          </h1>
          <p className="max-w-2xl mx-auto text-slate-400 text-lg">
            <code>zig-anything</code> records what your original TypeScript, Python, C, or Go code returns,
            throws, mutates, and prints — then replays every recorded case and fresh held-out inputs against
            your <code>src/port.zig</code> until all 14 gate checks pass.
          </p>

          <div className="max-w-2xl mx-auto bg-[#0d1117] border border-slate-800 rounded-xl p-4 flex items-center justify-between gap-4 font-mono text-sm">
            <code className="text-amber-300 truncate">
              zig build -Doptimize=ReleaseFast &amp;&amp; ./zig-out/bin/zig-anything doctor
            </code>
            <button
              onClick={copyQuickstart}
              className="shrink-0 px-3 py-1.5 rounded bg-[#f7a41d] text-slate-950 font-semibold hover:bg-amber-400 transition cursor-pointer"
            >
              {copied ? 'Copied' : 'Copy'}
            </button>
          </div>
        </section>

        {/* Loop */}
        <section id="loop" className="space-y-6">
          <h2 className="text-2xl font-bold">How the Verification Loop Works</h2>
          <div className="grid sm:grid-cols-2 lg:grid-cols-4 gap-4">
            {[
              ['1. Analyze', 'Scan units, SCC waves, 36 risks, and Zig stdlib/package fits with zero tokens.'],
              ['2. Bridge & Record', 'Generate WASM32 or C-ABI DLL wrappers; capture lossless traps & edge cases.'],
              ['3. Port in src/port.zig', 'Write clean Zig 0.16 code; compile and diff N/N recorded cases + stdout.'],
              ['4. 14-Check Gate & Enable', 'Verify fmt, tests, anti-cheat literals/spawns/runtime, held-out fuzz, then enable.'],
            ].map(([title, body]) => (
              <div key={title} className="rounded-xl bg-[#0d1117] border border-slate-800 p-5 space-y-2">
                <div className="font-mono font-semibold text-[#f7a41d]">{title}</div>
                <p className="text-sm text-slate-400">{body}</p>
              </div>
            ))}
          </div>
        </section>

        {/* Verified Demos & Selftest */}
        <section id="demos" className="space-y-6">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
            <h2 className="text-2xl font-bold">Verified Demos &amp; Adversarial Selftest</h2>
            <div className="flex flex-wrap gap-3 text-xs font-mono">
              <a
                href="https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/SKILL.md"
                target="_blank"
                rel="noreferrer"
                className="text-amber-300 hover:underline"
              >
                skills/zig-anything
              </a>
              <a
                href="https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-install/SKILL.md"
                target="_blank"
                rel="noreferrer"
                className="text-emerald-400 hover:underline"
              >
                skills/zig-install
              </a>
            </div>
          </div>
          <div className="grid sm:grid-cols-2 lg:grid-cols-4 gap-4">
            {[
              ['demo/fuzzy-zig', 'TypeScript -> WASM32', '40/40 recorded + 50/50 held-out', '14/14 PASS'],
              ['demo/colorsys-zig', 'Python -> DLL + ctypes', '80/80 recorded + 100/100 held-out', '14/14 PASS'],
              ['demo/c-math-zig', 'C -> C-ABI (-ffp-contract=off)', '80/80 recorded + 100/100 held-out', '14/14 PASS'],
              ['zig-anything selftest', 'TS / Python / C tamper suite', '13 planted bug classes · 0 unexpected', '38/38 PASS'],
            ].map(([title, kind, cases, badge]) => (
              <div key={title} className="rounded-xl bg-[#0d1117] border border-slate-800 p-5 space-y-2">
                <div className="flex items-center justify-between gap-2">
                  <span className="font-mono text-sm font-semibold text-slate-100">{title}</span>
                  <span className="font-mono text-[11px] px-2 py-0.5 rounded bg-emerald-500/10 text-emerald-400 border border-emerald-500/30 shrink-0">
                    {badge}
                  </span>
                </div>
                <div className="font-mono text-xs text-amber-300">{kind}</div>
                <p className="text-xs text-slate-400">{cases}</p>
              </div>
            ))}
          </div>
        </section>

        {/* Languages */}
        <section id="languages" className="space-y-6">
          <h2 className="text-2xl font-bold">Zero-Dependency Zig Bridges</h2>
          <div className="overflow-x-auto rounded-xl border border-slate-800 bg-[#0d1117]">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-slate-800 text-slate-400 font-mono text-xs uppercase">
                <tr>
                  <th className="px-4 py-3">Language</th>
                  <th className="px-4 py-3">Generated Zig Bridge</th>
                  <th className="px-4 py-3">Driver</th>
                  <th className="px-4 py-3">Shadow</th>
                  <th className="px-4 py-3">Enable</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-800/70">
                {LANGUAGES.map((l) => (
                  <tr key={l.name} className="hover:bg-slate-900/50">
                    <td className="px-4 py-3 font-medium text-slate-100">{l.name}</td>
                    <td className="px-4 py-3 font-mono text-xs text-amber-300">{l.bridge}</td>
                    <td className="px-4 py-3 text-slate-300">{l.driver}</td>
                    <td className="px-4 py-3 text-slate-300">{l.shadow}</td>
                    <td className="px-4 py-3 text-slate-300">{l.enable}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>

        {/* Commands */}
        <section id="commands" className="space-y-6">
          <div className="flex flex-col md:flex-row md:items-center justify-between gap-4">
            <h2 className="text-2xl font-bold">CLI & MCP Command Surface</h2>
            <div className="flex flex-wrap gap-2">
              {(['all', 'plan', 'unit', 'verify', 'whole-app', 'tooling'] as const).map((p) => (
                <button
                  key={p}
                  onClick={() => setPhase(p)}
                  className={`px-3 py-1 rounded-lg text-xs font-mono cursor-pointer border ${
                    phase === p
                      ? 'bg-[#f7a41d] text-slate-950 border-[#f7a41d] font-bold'
                      : 'bg-slate-900 text-slate-300 border-slate-800 hover:border-slate-700'
                  }`}
                >
                  {p}
                </button>
              ))}
            </div>
          </div>
          <input
            type="search"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Filter commands (e.g. gate, selftest, wasm, lift)..."
            className="w-full px-4 py-2.5 rounded-xl bg-[#0d1117] border border-slate-800 text-sm focus:outline-none focus:border-[#f7a41d]"
          />
          <div className="grid md:grid-cols-2 gap-3">
            {filtered.map((c) => (
              <div key={c.cmd} className="rounded-xl bg-[#0d1117] border border-slate-800 p-4 space-y-1.5">
                <div className="font-mono text-sm text-[#f7a41d]">{c.cmd}</div>
                <p className="text-sm text-slate-400">{c.desc}</p>
              </div>
            ))}
          </div>
        </section>

        {/* Gate */}
        <section id="gate" className="space-y-6">
          <h2 className="text-2xl font-bold">14-Point Anti-Cheat Gate & Selftest</h2>
          <div className="grid sm:grid-cols-2 lg:grid-cols-3 gap-3">
            {GATE_CHECKS.map(([name, desc]) => (
              <div key={name} className="rounded-lg bg-[#0d1117] border border-slate-800 px-4 py-3 flex items-start gap-3">
                <span className="font-mono text-xs px-2 py-0.5 rounded bg-emerald-500/10 text-emerald-400 border border-emerald-500/30 shrink-0 mt-0.5">
                  {name}
                </span>
                <span className="text-sm text-slate-300">{desc}</span>
              </div>
            ))}
          </div>
        </section>
      </main>

      <footer className="border-t border-slate-800 py-8 text-center text-sm text-slate-500">
        zig-anything · Pure Zig 0.16.0 rewrite inspired by erkamyaman/rust-anything · MIT License
      </footer>
    </div>
  );
}
