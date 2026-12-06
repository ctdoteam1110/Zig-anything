import { useEffect, useMemo, useRef, useState, type KeyboardEvent } from 'react';
import {
  BENCH_TRANSCRIPTS,
  COMMANDS,
  GATE_CHECKS,
  INSTALL_TABS,
  LANGUAGES,
  MCP_TOOLS,
  PIPELINE_STEPS,
  VERIFIED_DEMOS,
  type InstallTab,
  type Phase,
  type TranscriptTab,
} from './data';

type Theme = 'dark' | 'light';
type PhaseFilter = 'all' | Phase;

const PHASES: PhaseFilter[] = ['all', 'plan', 'unit', 'verify', 'whole-app', 'tooling'];

function readInitialTheme(): Theme {
  if (typeof document !== 'undefined') {
    const attr = document.documentElement.getAttribute('data-theme');
    if (attr === 'light' || attr === 'dark') return attr;
  }
  return 'dark';
}

function readUrlState(): { phase: PhaseFilter; q: string } {
  if (typeof window === 'undefined') return { phase: 'all', q: '' };
  const params = new URLSearchParams(window.location.search);
  const p = params.get('phase') as PhaseFilter | null;
  const q = params.get('q') ?? '';
  return {
    phase: p && PHASES.includes(p) ? p : 'all',
    q,
  };
}

function nextTabIndex(e: KeyboardEvent<HTMLButtonElement>, currentIdx: number, len: number): number | null {
  switch (e.key) {
    case 'ArrowRight':
      return (currentIdx + 1) % len;
    case 'ArrowLeft':
      return (currentIdx - 1 + len) % len;
    case 'Home':
      return 0;
    case 'End':
      return len - 1;
    default:
      return null;
  }
}

export default function App() {
  const initialUrl = useMemo(() => readUrlState(), []);
  const [theme, setTheme] = useState<Theme>(readInitialTheme);
  const [installId, setInstallId] = useState<InstallTab['id']>('source');
  const [benchId, setBenchId] = useState<TranscriptTab['id']>('gate');
  const [selectedGate, setSelectedGate] = useState<string>('behavior');
  const [phase, setPhase] = useState<PhaseFilter>(initialUrl.phase);
  const [query, setQuery] = useState<string>(initialUrl.q);
  const [copiedKey, setCopiedKey] = useState<string | null>(null);

  const mobileMenuRef = useRef<HTMLDetailsElement>(null);
  const mobileSummaryRef = useRef<HTMLElement>(null);
  const installTabRefs = useRef<(HTMLButtonElement | null)[]>([]);
  const benchTabRefs = useRef<(HTMLButtonElement | null)[]>([]);

  useEffect(() => {
    document.documentElement.setAttribute('data-theme', theme);
    try {
      localStorage.setItem('za-theme', theme);
    } catch {
      // Ignore storage errors in restricted contexts
    }
  }, [theme]);

  useEffect(() => {
    if (typeof window === 'undefined') return;
    const url = new URL(window.location.href);
    if (phase === 'all') url.searchParams.delete('phase');
    else url.searchParams.set('phase', phase);
    if (query.trim() === '') url.searchParams.delete('q');
    else url.searchParams.set('q', query);
    window.history.replaceState(null, '', url.toString());
  }, [phase, query]);

  useEffect(() => {
    const onPop = () => {
      const next = readUrlState();
      setPhase(next.phase);
      setQuery(next.q);
    };
    window.addEventListener('popstate', onPop);
    return () => window.removeEventListener('popstate', onPop);
  }, []);

  const activeInstall = useMemo(
    () => INSTALL_TABS.find((t) => t.id === installId) ?? INSTALL_TABS[0],
    [installId]
  );

  const activeBench = useMemo(
    () => BENCH_TRANSCRIPTS.find((t) => t.id === benchId) ?? BENCH_TRANSCRIPTS[0],
    [benchId]
  );

  const activeGateCheck = useMemo(
    () => GATE_CHECKS.find((g) => g.name === selectedGate) ?? GATE_CHECKS[0],
    [selectedGate]
  );

  const filteredCommands = useMemo(() => {
    const q = query.trim().toLowerCase();
    return COMMANDS.filter((c) => {
      if (phase !== 'all' && c.phase !== phase) return false;
      if (!q) return true;
      return c.cmd.toLowerCase().includes(q) || c.desc.toLowerCase().includes(q);
    });
  }, [phase, query]);

  const phaseCounts = useMemo(() => {
    const map: Record<PhaseFilter, number> = {
      all: COMMANDS.length,
      plan: 0,
      unit: 0,
      verify: 0,
      'whole-app': 0,
      tooling: 0,
    };
    for (const c of COMMANDS) map[c.phase] += 1;
    return map;
  }, []);

  async function copyText(key: string, text: string) {
    try {
      await navigator.clipboard.writeText(text);
      setCopiedKey(key);
      window.setTimeout(() => setCopiedKey((cur) => (cur === key ? null : cur)), 1800);
    } catch {
      setCopiedKey('error');
      window.setTimeout(() => setCopiedKey((cur) => (cur === 'error' ? null : cur)), 2000);
    }
  }

  function closeMobileMenu() {
    if (mobileMenuRef.current) {
      mobileMenuRef.current.open = false;
    }
  }

  function handleMobileMenuKeyDown(e: KeyboardEvent<HTMLDetailsElement>) {
    if (e.key === 'Escape') {
      closeMobileMenu();
      mobileSummaryRef.current?.focus();
    }
  }

  return (
    <div className="min-h-screen bg-[var(--bg)] text-[var(--text)]">
      <a href="#main-content" className="skip-link">
        Skip to main content
      </a>

      {/* Single-row Foundry Header */}
      <header
        className="sticky top-0 z-30 border-b border-[var(--border)] backdrop-blur"
        style={{ backgroundColor: 'var(--header-bg)' }}
      >
        <div className="max-w-6xl mx-auto px-4 sm:px-6 h-16 flex items-center justify-between gap-4">
          <div className="flex items-center gap-3 min-w-0">
            <a href="#top" className="flex items-center gap-2.5 min-h-10 text-[var(--text)] no-underline shrink-0">
              <img src="./logo.svg" alt="Zig Anything logo" width="32" height="32" className="w-8 h-8 rounded" />
              <span className="font-mono font-bold text-base sm:text-lg tracking-tight">
                zig<span className="text-[var(--accent)]">-anything</span>
              </span>
            </a>
            <a
              href="https://github.com/ctdoteam1110/Zig-anything/releases/tag/v0.1.0"
              target="_blank"
              rel="noreferrer"
              className="hidden sm:inline-flex items-center min-h-7 font-mono text-xs px-2.5 py-0.5 rounded border border-[var(--border-strong)] bg-[var(--surface)] text-[var(--accent)] hover:border-[var(--accent)] transition-colors"
            >
              v0.1.0 · Zig 0.16+
            </a>
          </div>

          <nav aria-label="Primary" className="hidden md:flex items-center gap-5 text-sm text-[var(--muted)]">
            <a href="#demos" className="inline-flex items-center min-h-9 hover:text-[var(--text)] transition-colors py-1">
              Proof
            </a>
            <a href="#gate" className="inline-flex items-center min-h-9 hover:text-[var(--text)] transition-colors py-1">
              Gate
            </a>
            <a href="#languages" className="inline-flex items-center min-h-9 hover:text-[var(--text)] transition-colors py-1">
              Languages
            </a>
            <a href="#commands" className="inline-flex items-center min-h-9 hover:text-[var(--text)] transition-colors py-1">
              Commands
            </a>
            <a
              href="https://github.com/ctdoteam1110/Zig-anything"
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center min-h-9 hover:text-[var(--text)] transition-colors py-1"
            >
              GitHub
            </a>
          </nav>

          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={() => setTheme((t) => (t === 'dark' ? 'light' : 'dark'))}
              aria-label={theme === 'dark' ? 'Switch to light theme' : 'Switch to dark theme'}
              className="min-h-10 px-3 rounded-md border border-[var(--border)] bg-[var(--surface)] text-xs font-mono text-[var(--text)] hover:border-[var(--border-strong)] transition-colors cursor-pointer"
            >
              Theme: {theme === 'dark' ? 'Dark' : 'Light'}
            </button>

            <details ref={mobileMenuRef} onKeyDown={handleMobileMenuKeyDown} className="relative md:hidden">
              <summary
                ref={mobileSummaryRef}
                className="list-none min-h-10 px-3 rounded-md border border-[var(--border)] bg-[var(--surface)] text-xs font-mono flex items-center cursor-pointer"
              >
                Menu
              </summary>
              <div className="absolute right-0 mt-2 w-56 rounded-lg border border-[var(--border-strong)] bg-[var(--surface)] p-2 shadow-lg flex flex-col gap-1 z-40">
                {[
                  ['#demos', 'Verified Demos'],
                  ['#gate', '14-Check Gate'],
                  ['#languages', 'Languages'],
                  ['#commands', 'Commands & MCP'],
                ].map(([href, label]) => (
                  <a
                    key={href}
                    href={href}
                    onClick={closeMobileMenu}
                    className="min-h-10 px-3 py-2 rounded text-sm text-[var(--text)] flex items-center hover:bg-[var(--surface-2)] transition-colors"
                  >
                    {label}
                  </a>
                ))}
                <a
                  href="https://github.com/ctdoteam1110/Zig-anything"
                  target="_blank"
                  rel="noreferrer"
                  onClick={closeMobileMenu}
                  className="min-h-10 px-3 py-2 rounded text-sm text-[var(--accent)] flex items-center hover:bg-[var(--surface-2)] transition-colors"
                >
                  GitHub Repository
                </a>
              </div>
            </details>
          </div>
        </div>
      </header>

      <main id="main-content">
        {/* Asymmetric Hero Workbench */}
        <section id="top" className="max-w-6xl mx-auto px-4 sm:px-6 pt-10 pb-12 sm:pt-14 sm:pb-16">
          <div className="grid lg:grid-cols-12 gap-8 lg:gap-10 items-start">
            {/* Left column: Clear value prop + Tabbed installer */}
            <div className="lg:col-span-6 min-w-0 space-y-6">
              <div className="space-y-3">
                <p className="font-mono text-xs text-[var(--accent)]">
                  Pure Zig 0.16.0 harness · Zero Cargo · Local only
                </p>
                <h1 className="text-3xl sm:text-5xl font-bold tracking-tight leading-[1.12]">
                  Port to <span className="text-[var(--accent)]">Zig</span>.
                  <br />
                  Prove behavior matches.
                </h1>
                <p className="text-base sm:text-lg text-[var(--muted)] max-w-xl">
                  <code>zig-anything</code> records what existing TypeScript, Python, or C code returns, throws, and
                  prints — then gates your agent&apos;s <code>src/port.zig</code> against every recorded case and
                  live held-out fuzz inputs.
                </p>
              </div>

              <div className="flex flex-wrap gap-3">
                <a
                  href="https://github.com/ctdoteam1110/Zig-anything/releases/tag/v0.1.0"
                  target="_blank"
                  rel="noreferrer"
                  className="min-h-11 px-4 py-2.5 rounded-md bg-[var(--accent)] text-[var(--accent-ink)] text-sm font-semibold inline-flex items-center hover:opacity-90 transition-opacity"
                >
                  Download Release v0.1.0
                </a>
                <a
                  href="https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/SKILL.md"
                  target="_blank"
                  rel="noreferrer"
                  className="min-h-11 px-4 py-2.5 rounded-md border border-[var(--border-strong)] bg-[var(--surface)] text-sm font-medium inline-flex items-center hover:border-[var(--accent)] transition-colors"
                >
                  Agent Skill Guide
                </a>
                <a
                  href="https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-install/SKILL.md"
                  target="_blank"
                  rel="noreferrer"
                  className="min-h-11 px-4 py-2.5 rounded-md border border-[var(--border)] bg-transparent text-sm text-[var(--muted)] hover:text-[var(--text)] inline-flex items-center transition-colors"
                >
                  Auto-install Zig 0.16+
                </a>
              </div>

              {/* Install Workbench Frame */}
              <div className="rounded-lg border border-[var(--border-strong)] bg-[var(--surface)] overflow-hidden">
                <div className="flex flex-wrap items-center justify-between gap-2 px-3 py-2 border-b border-[var(--border)] bg-[var(--surface-2)]">
                  <div role="tablist" aria-label="Install methods" className="flex flex-wrap gap-1">
                    {INSTALL_TABS.map((tab, idx) => {
                      const active = tab.id === installId;
                      return (
                        <button
                          key={tab.id}
                          ref={(el) => {
                            installTabRefs.current[idx] = el;
                          }}
                          id={`install-tab-${tab.id}`}
                          type="button"
                          role="tab"
                          aria-selected={active}
                          aria-controls={active ? `install-panel-${tab.id}` : undefined}
                          tabIndex={active ? 0 : -1}
                          onClick={() => setInstallId(tab.id)}
                          onKeyDown={(e) => {
                            const nextIdx = nextTabIndex(e, idx, INSTALL_TABS.length);
                            if (nextIdx !== null) {
                              e.preventDefault();
                              setInstallId(INSTALL_TABS[nextIdx].id);
                              installTabRefs.current[nextIdx]?.focus();
                            }
                          }}
                          className={`min-h-9 px-2.5 py-1 rounded text-xs font-mono cursor-pointer transition-colors ${
                            active
                              ? 'bg-[var(--accent)] text-[var(--accent-ink)] font-semibold'
                              : 'text-[var(--muted)] hover:text-[var(--text)]'
                          }`}
                        >
                          {tab.label}
                        </button>
                      );
                    })}
                  </div>
                  <button
                    type="button"
                    onClick={() => copyText('install', activeInstall.code)}
                    className="min-h-9 px-3 rounded border border-[var(--border-strong)] bg-[var(--surface)] text-xs font-mono text-[var(--text)] hover:border-[var(--accent)] cursor-pointer transition-colors"
                  >
                    {copiedKey === 'install' ? 'Copied' : copiedKey === 'error' ? 'Copy failed' : 'Copy'}
                  </button>
                </div>
                <div
                  id={`install-panel-${activeInstall.id}`}
                  role="tabpanel"
                  aria-labelledby={`install-tab-${activeInstall.id}`}
                  tabIndex={0}
                >
                  <pre
                    className="p-4 text-xs sm:text-[13px] leading-relaxed overflow-x-auto m-0"
                    style={{ backgroundColor: 'var(--code-bg)' }}
                  >
                    <code>{activeInstall.code}</code>
                  </pre>
                  <div className="px-4 py-2 border-t border-[var(--border)] text-xs text-[var(--muted)] flex items-center justify-between gap-2">
                    <span>{activeInstall.note}</span>
                    <span aria-live="polite" className="font-mono text-[var(--ok)]">
                      {copiedKey === 'install' ? 'Copied to clipboard' : ''}
                    </span>
                  </div>
                </div>
              </div>
            </div>

            {/* Right column: Live Interactive Verification Bench */}
            <div className="lg:col-span-6 min-w-0 rounded-lg border border-[var(--border-strong)] bg-[var(--surface)] overflow-hidden">
              <div className="px-3 py-2 border-b border-[var(--border)] bg-[var(--surface-2)] flex flex-wrap items-center justify-between gap-2">
                <div role="tablist" aria-label="Verification transcripts" className="flex flex-wrap gap-1">
                  {BENCH_TRANSCRIPTS.map((t, idx) => {
                    const active = t.id === benchId;
                    return (
                      <button
                        key={t.id}
                        ref={(el) => {
                          benchTabRefs.current[idx] = el;
                        }}
                        id={`bench-tab-${t.id}`}
                        type="button"
                        role="tab"
                        aria-selected={active}
                        aria-controls={active ? `bench-panel-${t.id}` : undefined}
                        tabIndex={active ? 0 : -1}
                        onClick={() => setBenchId(t.id)}
                        onKeyDown={(e) => {
                          const nextIdx = nextTabIndex(e, idx, BENCH_TRANSCRIPTS.length);
                          if (nextIdx !== null) {
                            e.preventDefault();
                            setBenchId(BENCH_TRANSCRIPTS[nextIdx].id);
                            benchTabRefs.current[nextIdx]?.focus();
                          }
                        }}
                        className={`min-h-9 px-2.5 py-1 rounded text-xs font-mono cursor-pointer transition-colors ${
                          active
                            ? 'bg-[var(--surface)] text-[var(--text)] border border-[var(--border-strong)] font-semibold'
                            : 'text-[var(--muted)] hover:text-[var(--text)] border border-transparent'
                        }`}
                      >
                        {t.label}
                      </button>
                    );
                  })}
                </div>
                <span className="font-mono text-xs text-[var(--muted)] tabular-nums">{activeBench.summary}</span>
              </div>

              <div
                id={`bench-panel-${activeBench.id}`}
                role="tabpanel"
                aria-labelledby={`bench-tab-${activeBench.id}`}
                tabIndex={0}
              >
                <div className="px-4 py-2.5 border-b border-[var(--border)] text-xs font-mono text-[var(--accent)] overflow-x-auto whitespace-nowrap">
                  $ {activeBench.cmd}
                </div>

                <div
                  className="p-4 font-mono text-xs leading-6 overflow-x-auto space-y-0.5 tabular-nums"
                  style={{ backgroundColor: 'var(--code-bg)' }}
                >
                  {activeBench.lines.map((line, i) => (
                    <div key={i} className="whitespace-pre flex gap-2">
                      {line.tag && (
                        <span
                          className="shrink-0 font-semibold"
                          style={{
                            color:
                              line.tag === 'PASS' || line.tag === 'FIX'
                                ? 'var(--ok)'
                                : line.tag === 'CAUGHT'
                                  ? 'var(--accent)'
                                  : 'var(--fail)',
                          }}
                        >
                          [{line.tag}]
                        </span>
                      )}
                      <span className={line.tag ? 'text-[var(--text)]' : 'text-[var(--muted)] font-semibold'}>
                        {line.text}
                      </span>
                    </div>
                  ))}
                </div>
              </div>
            </div>
          </div>
        </section>

        {/* Hairline 6-Step Pipeline Strip */}
        <section aria-label="Porting pipeline" className="border-y border-[var(--border)] bg-[var(--surface)]">
          <div className="max-w-6xl mx-auto px-px grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-6 gap-px bg-[var(--border)]">
            {PIPELINE_STEPS.map((s) => (
              <div key={s.num} className="min-w-0 bg-[var(--surface)] p-4 sm:p-5 space-y-1.5">
                <div className="flex items-center justify-between gap-2 font-mono text-xs">
                  <span className="text-[var(--muted)] tabular-nums">{s.num}</span>
                  <span className="text-[var(--accent)]">{s.role}</span>
                </div>
                <div className="font-mono font-bold text-sm">{s.cmd}</div>
                <p className="text-xs text-[var(--muted)] leading-relaxed break-words">{s.detail}</p>
              </div>
            ))}
          </div>
        </section>

        <div className="max-w-6xl mx-auto px-4 sm:px-6 py-14 space-y-16">
          {/* Verified Demos Table */}
          <section id="demos" className="space-y-4">
            <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-2">
              <div>
                <h2 className="text-2xl font-bold tracking-tight">Verified Demos &amp; Adversarial Selftest</h2>
                <p className="text-sm text-[var(--muted)]">
                  Every demo below is reproducible locally via{' '}
                  <code>./zig-out/bin/zig-anything gate &lt;pkg&gt;</code>.
                </p>
              </div>
              <a
                href="https://github.com/ctdoteam1110/Zig-anything/blob/main/demo/README.md"
                target="_blank"
                rel="noreferrer"
                className="inline-flex items-center min-h-8 text-sm font-mono text-[var(--accent)] hover:underline shrink-0"
              >
                demo/README.md
              </a>
            </div>

            <div className="overflow-x-auto rounded-lg border border-[var(--border-strong)] bg-[var(--surface)]">
              <table className="w-full text-left text-sm border-collapse">
                <caption className="sr-only">
                  End-to-end verified demos and selftest results for zig-anything
                </caption>
                <thead className="border-b border-[var(--border)] bg-[var(--surface-2)] font-mono text-xs text-[var(--muted)]">
                  <tr>
                    <th scope="col" className="px-4 py-3 font-semibold">Target</th>
                    <th scope="col" className="px-4 py-3 font-semibold">Bridge</th>
                    <th scope="col" className="px-4 py-3 font-semibold">Behavior</th>
                    <th scope="col" className="px-4 py-3 font-semibold">Result</th>
                    <th scope="col" className="px-4 py-3 font-semibold">Single-call bench</th>
                    <th scope="col" className="px-4 py-3 font-semibold">Artifacts</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[var(--border)] tabular-nums">
                  {VERIFIED_DEMOS.map((d) => (
                    <tr key={d.repoPath} className="hover:bg-[var(--surface-2)] transition-colors">
                      <td className="px-4 py-3">
                        <div className="font-mono font-semibold">{d.repoPath}</div>
                        <div className="text-xs text-[var(--muted)]">{d.source}</div>
                      </td>
                      <td className="px-4 py-3 font-mono text-xs text-[var(--muted)]">{d.bridge}</td>
                      <td className="px-4 py-3 text-xs">
                        <div>{d.recorded}</div>
                        <div className="text-[var(--muted)]">+ {d.heldOut} held-out</div>
                      </td>
                      <td className="px-4 py-3">
                        <span
                          className="inline-block font-mono text-xs font-semibold px-2 py-0.5 rounded"
                          style={{ backgroundColor: 'var(--ok-tint)', color: 'var(--ok)' }}
                        >
                          {d.gate}
                        </span>
                      </td>
                      <td className="px-4 py-3 text-xs text-[var(--muted)]">{d.singleCallNote}</td>
                      <td className="px-4 py-3 font-mono text-xs whitespace-nowrap">
                        <div className="inline-flex items-center gap-3">
                          <a
                            href={d.reportUrl}
                            target="_blank"
                            rel="noreferrer"
                            className="inline-flex items-center min-h-7 px-1 text-[var(--accent)] hover:underline"
                          >
                            Report
                          </a>
                          <a
                            href={d.cardUrl}
                            target="_blank"
                            rel="noreferrer"
                            className="inline-flex items-center min-h-7 px-1 text-[var(--muted)] hover:text-[var(--text)] hover:underline"
                          >
                            Card SVG
                          </a>
                        </div>
                      </td>
                    </tr>
                  ))}
                  <tr className="hover:bg-[var(--surface-2)] transition-colors">
                    <td className="px-4 py-3">
                      <div className="font-mono font-semibold">zig-anything selftest</div>
                      <div className="text-xs text-[var(--muted)]">TS, Python, C tamper fixtures</div>
                    </td>
                    <td className="px-4 py-3 font-mono text-xs text-[var(--muted)]">13 planted failure classes</td>
                    <td className="px-4 py-3 text-xs">
                      <div>Every bug caught by expected guard</div>
                      <div className="text-[var(--muted)]">0 unexpected · 0 not-caught</div>
                    </td>
                    <td className="px-4 py-3">
                      <span
                        className="inline-block font-mono text-xs font-semibold px-2 py-0.5 rounded"
                        style={{ backgroundColor: 'var(--ok-tint)', color: 'var(--ok)' }}
                      >
                        38/38 PASS
                      </span>
                    </td>
                    <td className="px-4 py-3 text-xs text-[var(--muted)]">Verified in CI (Linux/macOS/Win)</td>
                    <td className="px-4 py-3 font-mono text-xs">
                      <a
                        href="https://github.com/ctdoteam1110/Zig-anything/blob/main/src/selftest.zig"
                        target="_blank"
                        rel="noreferrer"
                        className="inline-flex items-center min-h-7 px-1 text-[var(--accent)] hover:underline"
                      >
                        src/selftest.zig
                      </a>
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
            <p className="text-xs text-[var(--muted)]">
              Marshaling one small leaf call across JSON/WASM or CFFI costs more than its work (<code>bench</code>{' '}
              reports those micro-calls as <code>batch-recommended</code>). Pass <code>--batch fn:param</code> or port
              enclosing hot loops to keep slices resident in Zig.
            </p>
          </section>

          {/* Interactive 14-Check Gate Workbench */}
          <section id="gate" className="space-y-4">
            <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-2">
              <div>
                <h2 className="text-2xl font-bold tracking-tight">14-Point Gate Inspector</h2>
                <p className="text-sm text-[var(--muted)]">
                  No port ships until every hygiene, anti-cheat, recording-integrity, and live held-out check passes.
                  Select any check to inspect what <code>src/gate.zig</code> enforces.
                </p>
              </div>
              <span className="font-mono text-xs text-[var(--muted)] tabular-nums">14/14 mandatory checks</span>
            </div>

            <div className="rounded-lg border border-[var(--border-strong)] bg-[var(--surface)] grid lg:grid-cols-12 overflow-hidden">
              <div className="lg:col-span-5 min-w-0 border-b lg:border-b-0 lg:border-r border-[var(--border)] grid grid-cols-2 gap-px bg-[var(--border)]">
                {GATE_CHECKS.map((chk) => {
                  const selected = chk.name === activeGateCheck.name;
                  return (
                    <button
                      key={chk.name}
                      type="button"
                      aria-pressed={selected}
                      onClick={() => setSelectedGate(chk.name)}
                      className={`min-w-0 min-h-11 px-3 py-2.5 text-left font-mono text-xs flex items-center justify-between gap-2 cursor-pointer transition-colors ${
                        selected
                          ? 'bg-[var(--surface-2)] text-[var(--accent)] font-bold'
                          : 'bg-[var(--surface)] text-[var(--text)] hover:bg-[var(--surface-2)]'
                      }`}
                    >
                      <span className="truncate">{chk.name}</span>
                      <span className="tabular-nums text-[11px] text-[var(--muted)]">
                        {String(chk.index).padStart(2, '0')}
                      </span>
                    </button>
                  );
                })}
              </div>

              <div className="lg:col-span-7 min-w-0 p-6 space-y-5 flex flex-col justify-between">
                <div className="space-y-4">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <div className="flex items-center gap-2.5">
                      <span className="font-mono text-sm font-bold px-2.5 py-1 rounded bg-[var(--accent-tint)] text-[var(--accent)] tabular-nums">
                        Check #{String(activeGateCheck.index).padStart(2, '0')}
                      </span>
                      <h3 className="font-mono text-xl font-bold">{activeGateCheck.name}</h3>
                    </div>
                    <span className="font-mono text-xs text-[var(--muted)]">{activeGateCheck.group}</span>
                  </div>

                  <p className="text-sm sm:text-base leading-relaxed">{activeGateCheck.enforces}</p>

                  <div className="space-y-1.5">
                    <div className="font-mono text-xs text-[var(--muted)]">Example failure diagnostic</div>
                    <pre
                      className="p-3 rounded border border-[var(--border)] text-xs overflow-x-auto m-0"
                      style={{ backgroundColor: 'var(--code-bg)', color: 'var(--fail)' }}
                    >
                      <code>[FAIL] {activeGateCheck.name.padEnd(15)} {activeGateCheck.failureExample}</code>
                    </pre>
                  </div>
                </div>

                <div className="pt-4 border-t border-[var(--border)] flex flex-wrap items-center justify-between gap-2 text-xs">
                  <span className="text-[var(--muted)]">
                    <strong className="text-[var(--text)]">Selftest proof:</strong> {activeGateCheck.caughtBySelftest}
                  </span>
                </div>
              </div>
            </div>
          </section>

          {/* Language Matrix */}
          <section id="languages" className="space-y-4">
            <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-2">
              <div>
                <h2 className="text-2xl font-bold tracking-tight">Supported Source Languages</h2>
                <p className="text-sm text-[var(--muted)]">
                  Analyzed statically for 36 semantic risks; live recording/held-out verification on TS/JS, Python, and
                  C, plus scaffolded C-ABI bridges for 8 additional languages.
                </p>
              </div>
              <a
                href="https://github.com/ctdoteam1110/Zig-anything/blob/main/docs/STATUS.md"
                target="_blank"
                rel="noreferrer"
                className="inline-flex items-center min-h-8 text-sm font-mono text-[var(--accent)] hover:underline shrink-0"
              >
                docs/STATUS.md
              </a>
            </div>

            <div className="overflow-x-auto rounded-lg border border-[var(--border-strong)] bg-[var(--surface)]">
              <table className="w-full text-left text-sm border-collapse">
                <caption className="sr-only">Language bridge strategies and verification status</caption>
                <thead className="border-b border-[var(--border)] bg-[var(--surface-2)] font-mono text-xs text-[var(--muted)]">
                  <tr>
                    <th scope="col" className="px-4 py-3 font-semibold">Language</th>
                    <th scope="col" className="px-4 py-3 font-semibold">Status</th>
                    <th scope="col" className="px-4 py-3 font-semibold">Generated Zig Bridge</th>
                    <th scope="col" className="px-4 py-3 font-semibold">Driver / Toolchain</th>
                    <th scope="col" className="px-4 py-3 font-semibold">Rollout</th>
                    <th scope="col" className="px-4 py-3 font-semibold">Guide</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[var(--border)]">
                  {LANGUAGES.map((l) => (
                    <tr key={l.name} className="hover:bg-[var(--surface-2)] transition-colors">
                      <td className="px-4 py-3 font-medium">{l.name}</td>
                      <td className="px-4 py-3">
                        <span
                          className="inline-block font-mono text-xs font-semibold px-2 py-0.5 rounded"
                          style={
                            l.status === 'Verified'
                              ? { backgroundColor: 'var(--ok-tint)', color: 'var(--ok)' }
                              : { backgroundColor: 'var(--surface-2)', color: 'var(--muted)' }
                          }
                        >
                          {l.status}
                        </span>
                      </td>
                      <td className="px-4 py-3 font-mono text-xs text-[var(--accent)]">{l.bridge}</td>
                      <td className="px-4 py-3 text-xs text-[var(--muted)]">{l.driver}</td>
                      <td className="px-4 py-3 font-mono text-xs text-[var(--muted)]">{l.shadowEnable}</td>
                      <td className="px-4 py-3 font-mono text-xs">
                        <a
                          href={l.guideUrl}
                          target="_blank"
                          rel="noreferrer"
                          className="inline-flex items-center min-h-7 px-1 text-[var(--accent)] hover:underline"
                        >
                          Read
                        </a>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </section>

          {/* Dense Command & MCP Ledger with URL State */}
          <section id="commands" className="space-y-4">
            <div className="flex flex-col md:flex-row md:items-end justify-between gap-4">
              <div>
                <h2 className="text-2xl font-bold tracking-tight">CLI &amp; MCP Command Ledger</h2>
                <p className="text-sm text-[var(--muted)]">
                  Filters sync directly to the URL so searches remain shareable and navigable.
                </p>
              </div>
              <div className="flex flex-wrap gap-1.5" role="group" aria-label="Filter commands by phase">
                {PHASES.map((p) => {
                  const active = phase === p;
                  return (
                    <button
                      key={p}
                      type="button"
                      aria-pressed={active}
                      onClick={() => setPhase(p)}
                      className={`min-h-9 px-3 py-1 rounded text-xs font-mono cursor-pointer border transition-colors tabular-nums ${
                        active
                          ? 'bg-[var(--accent)] text-[var(--accent-ink)] border-[var(--accent)] font-bold'
                          : 'bg-[var(--surface)] text-[var(--muted)] border-[var(--border)] hover:text-[var(--text)]'
                      }`}
                    >
                      {p} ({phaseCounts[p]})
                    </button>
                  );
                })}
              </div>
            </div>

            <div className="flex flex-col sm:flex-row gap-2 sm:items-end">
              <div className="flex-1 space-y-1">
                <label htmlFor="command-search" className="block text-xs font-mono text-[var(--muted)]">
                  Filter CLI commands by name, flag, or purpose
                </label>
                <div className="flex gap-2">
                  <input
                    id="command-search"
                    type="search"
                    value={query}
                    onChange={(e) => setQuery(e.target.value)}
                    placeholder="Type e.g. gate, selftest, wasm, lift, --redact..."
                    className="w-full min-h-11 px-3.5 py-2 rounded-md bg-[var(--surface)] border border-[var(--border-strong)] text-base sm:text-sm text-[var(--text)] placeholder:text-[var(--muted)] focus:border-[var(--accent)]"
                  />
                  {query.length > 0 && (
                    <button
                      type="button"
                      onClick={() => setQuery('')}
                      className="min-h-11 px-3 rounded-md border border-[var(--border)] bg-[var(--surface)] text-xs font-mono text-[var(--muted)] hover:text-[var(--text)] cursor-pointer transition-colors"
                    >
                      Clear
                    </button>
                  )}
                </div>
              </div>
            </div>

            {filteredCommands.length === 0 ? (
              <div className="rounded-lg border border-[var(--border-strong)] bg-[var(--surface)] p-8 text-center space-y-3">
                <p className="text-sm font-medium">
                  No commands match <code>&quot;{query}&quot;</code> in phase <code>{phase}</code>.
                </p>
                <button
                  type="button"
                  onClick={() => {
                    setPhase('all');
                    setQuery('');
                  }}
                  className="min-h-10 px-4 py-2 rounded-md bg-[var(--accent)] text-[var(--accent-ink)] text-xs font-mono font-semibold cursor-pointer"
                >
                  Reset filters
                </button>
              </div>
            ) : (
              <div className="rounded-lg border border-[var(--border-strong)] bg-[var(--surface)] divide-y divide-[var(--border)]">
                {filteredCommands.map((c) => {
                  const key = `cmd:${c.cmd}`;
                  return (
                    <div
                      key={c.cmd}
                      className="px-4 py-3 flex flex-col sm:flex-row sm:items-center justify-between gap-2 hover:bg-[var(--surface-2)] transition-colors"
                    >
                      <div className="min-w-0 space-y-0.5">
                        <div className="flex flex-wrap items-center gap-2">
                          <code className="text-xs sm:text-sm font-semibold text-[var(--accent)] break-all">{c.cmd}</code>
                          <span className="font-mono text-[11px] px-1.5 py-0.5 rounded bg-[var(--surface-2)] text-[var(--muted)] border border-[var(--border)]">
                            {c.phase}
                          </span>
                        </div>
                        <p className="text-xs sm:text-sm text-[var(--muted)]">{c.desc}</p>
                      </div>
                      <button
                        type="button"
                        onClick={() => copyText(key, c.cmd)}
                        aria-label={`Copy command ${c.cmd}`}
                        className="self-start sm:self-center shrink-0 min-h-9 px-2.5 rounded border border-[var(--border)] bg-[var(--surface)] text-xs font-mono text-[var(--muted)] hover:text-[var(--text)] hover:border-[var(--border-strong)] cursor-pointer transition-colors"
                      >
                        {copiedKey === key ? 'Copied' : 'Copy'}
                      </button>
                    </div>
                  );
                })}
              </div>
            )}

            <details className="rounded-lg border border-[var(--border)] bg-[var(--surface)]">
              <summary className="px-4 py-3 font-mono text-xs sm:text-sm font-semibold cursor-pointer hover:bg-[var(--surface-2)] transition-colors">
                32 MCP tools served over stdio (<code>zig-anything mcp</code>)
              </summary>
              <div className="px-4 py-3 border-t border-[var(--border)] flex flex-wrap gap-1.5">
                {MCP_TOOLS.map((tool) => (
                  <code
                    key={tool}
                    className="text-xs px-2 py-0.5 rounded bg-[var(--surface-2)] border border-[var(--border)] text-[var(--text)]"
                  >
                    {tool}
                  </code>
                ))}
              </div>
            </details>
          </section>
        </div>
      </main>

      <footer className="border-t border-[var(--border)] bg-[var(--surface)]">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 py-8 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4 text-xs text-[var(--muted)]">
          <div>
            <strong className="text-[var(--text)]">zig-anything</strong> · Pure Zig 0.16.0 rewrite inspired by{' '}
            <a href="https://github.com/erkamyaman/rust-anything" target="_blank" rel="noreferrer" className="underline hover:text-[var(--text)]">
              erkamyaman/rust-anything
            </a>{' '}
            · MIT License
          </div>
          <div className="flex flex-wrap gap-3 font-mono">
            <a
              href="https://github.com/ctdoteam1110/Zig-anything"
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center min-h-7 px-1 hover:text-[var(--text)]"
            >
              Repo
            </a>
            <a
              href="https://github.com/ctdoteam1110/Zig-anything/releases/tag/v0.1.0"
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center min-h-7 px-1 hover:text-[var(--text)]"
            >
              Release v0.1.0
            </a>
            <a
              href="https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/SKILL.md"
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center min-h-7 px-1 hover:text-[var(--text)]"
            >
              Skills
            </a>
            <a
              href="https://github.com/ctdoteam1110/Zig-anything/blob/main/docs/privacy.md"
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center min-h-7 px-1 hover:text-[var(--text)]"
            >
              Privacy
            </a>
          </div>
        </div>
      </footer>
    </div>
  );
}
