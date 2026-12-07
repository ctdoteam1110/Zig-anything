import { Fragment, useEffect, useMemo, useRef, useState, type KeyboardEvent } from 'react';
import {
  BENCH_TRANSCRIPTS,
  COMMANDS,
  GATE_CHECKS,
  INSTALL_TABS,
  LANGUAGES,
  MCP_TOOLS,
  PIPELINE_STEPS,
  VERIFIED_DEMOS,
  type GateCheck,
  type InstallTab,
  type Phase,
  type TranscriptTab,
} from './data';

const COL_ZONES = ['A1', 'B1', 'C1', 'D1', 'E1', 'F1'];
const HERO_ROW_ZONES = ['1', '2', '3', '4'];
const SHEET_ROW_ZONES = ['5', '6', '7', '8', '9', '10', '11', '12'];

const PHASES: readonly Phase[] = ['plan', 'unit', 'verify', 'whole-app', 'tooling'];

const PHASE_LABELS: Record<'all' | Phase, string> = {
  all: 'All',
  plan: 'plan',
  unit: 'unit',
  verify: 'verify',
  'whole-app': 'whole-app',
  tooling: 'tooling',
};

const GATE_GROUPS: readonly GateCheck['group'][] = [
  'Hygiene & Build',
  'Anti-Cheat Guards',
  'Behavior & Coverage',
];

const INSTALL_CMD_PREVIEWS: Record<InstallTab['id'], string> = {
  source: 'zig build -Doptimize=ReleaseFast',
  agent: 'zig-anything go -- <slow command>',
  release: 'sha256sum -c SHA256SUMS.txt',
  zig: 'brew install zig  # >= 0.16.0',
};

function useIsDesktop(): boolean {
  const [isDesktop, setIsDesktop] = useState<boolean>(() => {
    if (typeof window === 'undefined' || typeof window.matchMedia !== 'function') return true;
    return window.matchMedia('(min-width: 900px)').matches;
  });

  useEffect(() => {
    if (typeof window === 'undefined' || typeof window.matchMedia !== 'function') return;
    const mq = window.matchMedia('(min-width: 900px)');
    const onChange = (e: MediaQueryListEvent) => setIsDesktop(e.matches);
    setIsDesktop(mq.matches);
    mq.addEventListener('change', onChange);
    return () => mq.removeEventListener('change', onChange);
  }, []);

  return isDesktop;
}

function readInitialSearch(): { phase: 'all' | Phase; q: string } {
  if (typeof window === 'undefined') return { phase: 'all', q: '' };
  try {
    const params = new URLSearchParams(window.location.search);
    const rawPhase = params.get('phase') ?? '';
    const phase = PHASES.includes(rawPhase as Phase) ? (rawPhase as Phase) : 'all';
    const q = params.get('q') ?? '';
    return { phase, q };
  } catch {
    return { phase: 'all', q: '' };
  }
}

function nextTabIndex(e: KeyboardEvent<HTMLButtonElement>, currentIdx: number, len: number): number | null {
  switch (e.key) {
    case 'ArrowRight':
    case 'ArrowDown':
      return (currentIdx + 1) % len;
    case 'ArrowLeft':
    case 'ArrowUp':
      return (currentIdx - 1 + len) % len;
    case 'Home':
      return 0;
    case 'End':
      return len - 1;
    default:
      return null;
  }
}

function renderInlineCode(text: string) {
  const parts = text.split(/(`[^`]+`)/g);
  return parts.map((part, idx) => {
    if (part.startsWith('`') && part.endsWith('`') && part.length >= 2) {
      return (
        <code
          key={idx}
          className="font-mono text-[0.92em] px-1 py-0.5 bg-[var(--bp-deep)] border border-[var(--bp-line-soft)] text-[var(--bp-cyan)]"
        >
          {part.slice(1, -1)}
        </code>
      );
    }
    return <Fragment key={idx}>{part}</Fragment>;
  });
}

function BrandMarkSvg({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 64 54" className={className} aria-hidden="true" fill="none">
      <polygon points="5,11 24,11 14,21 14,37 5,46" fill="#E8EFF5" />
      <polygon points="27,11 43,11 57,4 30,36 42,36 34,45 17,45 6,51 33,19 20,19" fill="#E8EFF5" />
      <polygon points="58,10 58,45 39,45 49,35 49,19" fill="#E8EFF5" />
    </svg>
  );
}

function ArrowRightSvg({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 20 12" className={className} aria-hidden="true" fill="none">
      <path d="M1 6H18M13 1L18 6L13 11" stroke="currentColor" strokeWidth="1.6" strokeLinecap="square" />
    </svg>
  );
}

export default function App() {
  const isDesktop = useIsDesktop();
  const initialSearch = useMemo(() => readInitialSearch(), []);

  const [installId, setInstallId] = useState<InstallTab['id']>('source');
  const [transcriptId, setTranscriptId] = useState<TranscriptTab['id']>('gate');
  const [highlightedDemo, setHighlightedDemo] = useState<string | null>(null);
  const [demoTraceTick, setDemoTraceTick] = useState<number>(0);
  const [transcriptTraceTick, setTranscriptTraceTick] = useState<number>(0);
  const [activeGateIndex, setActiveGateIndex] = useState<number>(0);
  const [langFilter, setLangFilter] = useState<'all' | 'Verified' | 'Scaffolded'>('all');
  const [phaseFilter, setPhaseFilter] = useState<'all' | Phase>(initialSearch.phase);
  const [query, setQuery] = useState<string>(initialSearch.q);
  const [copiedKey, setCopiedKey] = useState<string | null>(null);

  const heroInstallTabRefs = useRef<(HTMLButtonElement | null)[]>([]);
  const fullInstallTabRefs = useRef<(HTMLButtonElement | null)[]>([]);
  const transcriptTabRefs = useRef<(HTMLButtonElement | null)[]>([]);

  const activeInstall = useMemo(
    () => INSTALL_TABS.find((t) => t.id === installId) ?? INSTALL_TABS[0],
    [installId]
  );

  const activeTranscript = useMemo(
    () => BENCH_TRANSCRIPTS.find((t) => t.id === transcriptId) ?? BENCH_TRANSCRIPTS[0],
    [transcriptId]
  );

  const activeGateCheck = GATE_CHECKS[activeGateIndex] ?? GATE_CHECKS[0];

  const filteredLanguages = useMemo(() => {
    if (langFilter === 'all') return LANGUAGES;
    return LANGUAGES.filter((item) => item.status === langFilter);
  }, [langFilter]);

  const phaseCounts = useMemo(() => {
    const counts: Record<'all' | Phase, number> = {
      all: COMMANDS.length,
      plan: 0,
      unit: 0,
      verify: 0,
      'whole-app': 0,
      tooling: 0,
    };
    for (const c of COMMANDS) {
      counts[c.phase] += 1;
    }
    return counts;
  }, []);

  const normalizedQuery = query.trim().toLowerCase();

  const filteredCommands = useMemo(() => {
    return COMMANDS.filter((entry) => {
      if (phaseFilter !== 'all' && entry.phase !== phaseFilter) return false;
      if (!normalizedQuery) return true;
      return (
        entry.cmd.toLowerCase().includes(normalizedQuery) ||
        entry.desc.toLowerCase().includes(normalizedQuery) ||
        entry.phase.toLowerCase().includes(normalizedQuery)
      );
    });
  }, [phaseFilter, normalizedQuery]);

  const filteredMcpTools = useMemo(() => {
    if (!normalizedQuery) return MCP_TOOLS;
    return MCP_TOOLS.filter((tool) => tool.toLowerCase().includes(normalizedQuery));
  }, [normalizedQuery]);

  useEffect(() => {
    if (typeof window === 'undefined') return;
    try {
      const url = new URL(window.location.href);
      if (phaseFilter === 'all') {
        url.searchParams.delete('phase');
      } else {
        url.searchParams.set('phase', phaseFilter);
      }
      const trimmed = query.trim();
      if (trimmed) {
        url.searchParams.set('q', trimmed);
      } else {
        url.searchParams.delete('q');
      }
      const nextSearch = url.searchParams.toString();
      const nextUrl = `${url.pathname}${nextSearch ? `?${nextSearch}` : ''}${url.hash}`;
      window.history.replaceState(null, '', nextUrl);
    } catch {
      // Ignore sandbox history restrictions
    }
  }, [phaseFilter, query]);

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

  function jumpToDemo(repoPath: string) {
    setHighlightedDemo(repoPath);
    setDemoTraceTick((n) => n + 1);
    if (typeof document !== 'undefined') {
      document.getElementById('demos')?.scrollIntoView({ behavior: 'smooth', block: 'start' });
    }
  }

  function jumpToTranscript(id: TranscriptTab['id']) {
    setTranscriptId(id);
    setTranscriptTraceTick((n) => n + 1);
    if (typeof document !== 'undefined') {
      document.getElementById('proof-transcripts')?.scrollIntoView({ behavior: 'smooth', block: 'start' });
    }
  }

  function resetCommandFilters() {
    setPhaseFilter('all');
    setQuery('');
  }

  const verifiedCount = LANGUAGES.filter((l) => l.status === 'Verified').length;
  const scaffoldedCount = LANGUAGES.filter((l) => l.status === 'Scaffolded').length;

  return (
    <div className="min-h-screen bg-[var(--bp-ground)] text-[var(--bp-chalk)]">
      <a href="#main-content" className="skip-link">
        Skip to main content
      </a>

      <main id="main-content" className="w-full max-w-[1600px] mx-auto">
        {isDesktop ? (
          <section
            id="top"
            aria-label="Zig Anything orthographic verification blueprint"
            className="bp-grid-surface bp-hero-sheet"
            style={{ backgroundImage: "url('./assets/plates/blueprint-grid-texture.png')" }}
          >
            {/* Double-ruled perimeter border bars with millimeter coordinate ticks */}
            <div
              aria-hidden="true"
              className="grid grid-cols-6 items-start bg-[var(--bp-margin)] px-[2.18%]"
              style={{
                position: 'absolute',
                left: 'var(--r-perimeter-top-x)',
                top: 'var(--r-perimeter-top-y)',
                width: 'var(--r-perimeter-top-w)',
                height: 'var(--r-perimeter-top-h)',
                boxShadow:
                  'inset 0 -1.5px 0 rgba(232,239,245,0.88), inset 0 -5px 0 #071e38, inset 0 -6.5px 0 rgba(232,239,245,0.62)',
              }}
            >
              {COL_ZONES.map((z) => (
                <span
                  key={`t-${z}`}
                  className="bp-zone-tick h-[68%] flex items-center justify-center font-mono text-[var(--bp-chalk)] tracking-wider"
                  style={{ fontSize: '0.96cqw' }}
                >
                  {z}
                </span>
              ))}
            </div>

            <div
              aria-hidden="true"
              className="px-[1.45%]"
              style={{
                position: 'absolute',
                left: 'var(--r-perimeter-bottom-x)',
                top: 'var(--r-perimeter-bottom-y)',
                width: 'var(--r-perimeter-bottom-w)',
                height: 'var(--r-perimeter-bottom-h)',
                backgroundColor: '#08263f',
              }}
            >
              <div className="w-full h-full flex flex-col">
                <div className="h-[28%] w-full border-x-[1.5px] border-b-[1.5px] border-[rgba(244,248,248,0.85)]" />
                <div className="flex-1 grid grid-cols-6 px-[0.75%]">
                  {COL_ZONES.map((z) => (
                    <span
                      key={`b-${z}`}
                      className="h-full flex items-center justify-center font-mono font-medium text-[#f4f8f8] tracking-wider border-l-[1.5px] last:border-r-[1.5px] border-[rgba(244,248,248,0.82)]"
                      style={{ fontSize: '1.00cqw', lineHeight: 1 }}
                    >
                      {z}
                    </span>
                  ))}
                </div>
              </div>
            </div>

            <div
              aria-hidden="true"
              className="flex items-stretch"
              style={{
                position: 'absolute',
                left: 'var(--r-perimeter-left-x)',
                top: 'var(--r-perimeter-left-y)',
                width: 'var(--r-perimeter-left-w)',
                height: 'var(--r-perimeter-left-h)',
                backgroundColor: '#08263f',
              }}
            >
              <div className="w-[74%] h-full flex flex-col">
                {HERO_ROW_ZONES.map((r, idx) => (
                  <span
                    key={`l-${r}`}
                    className="relative flex-1 flex items-center justify-center font-mono font-medium text-[#f4f8f8]"
                    style={{ fontSize: '1.02cqw' }}
                  >
                    {r}
                    {idx < HERO_ROW_ZONES.length - 1 ? (
                      <span className="absolute bottom-0 right-0 w-[58%] h-[1.5px] bg-[rgba(244,248,248,0.85)]" />
                    ) : null}
                  </span>
                ))}
              </div>
              <div className="w-[26%] h-full border-l-[1.5px] border-r border-[rgba(244,248,248,0.86)] bg-[#08263f]" />
            </div>

            <div
              aria-hidden="true"
              className="flex items-stretch"
              style={{
                position: 'absolute',
                left: 'var(--r-perimeter-right-x)',
                top: 'var(--r-perimeter-right-y)',
                width: 'var(--r-perimeter-right-w)',
                height: 'var(--r-perimeter-right-h)',
                backgroundColor: '#08263f',
              }}
            >
              <div className="w-[26%] h-full border-l border-r-[1.5px] border-[rgba(244,248,248,0.86)] bg-[#08263f]" />
              <div className="w-[74%] h-full flex flex-col">
                {HERO_ROW_ZONES.map((r, idx) => (
                  <span
                    key={`r-${r}`}
                    className="relative flex-1 flex items-center justify-center font-mono font-medium text-[#f4f8f8]"
                    style={{ fontSize: '1.02cqw' }}
                  >
                    {r}
                    {idx < HERO_ROW_ZONES.length - 1 ? (
                      <span className="absolute bottom-0 left-0 w-[58%] h-[1.5px] bg-[rgba(244,248,248,0.85)]" />
                    ) : null}
                  </span>
                ))}
              </div>
            </div>

            {/* Blueprint Top Title Strip */}
            <header
              className="bg-[var(--bp-header)] border-b-[1.5px] border-[var(--bp-line)]"
              style={{
                position: 'absolute',
                left: 'var(--r-header-bar-x)',
                top: 'var(--r-header-bar-y)',
                width: 'var(--r-header-bar-w)',
                height: 'var(--r-header-bar-h)',
              }}
            >
              <div
                aria-hidden="true"
                className="h-full border-r-[1.5px] border-[var(--bp-line)]"
                style={{ width: '19.75%' }}
              />
            </header>

            <a
              href="#top"
              aria-label="zig-anything home"
              className="flex items-center justify-center"
              style={{
                position: 'absolute',
                left: 'var(--r-brand-mark-x)',
                top: 'var(--r-brand-mark-y)',
                width: 'var(--r-brand-mark-w)',
                height: 'var(--r-brand-mark-h)',
              }}
            >
              <BrandMarkSvg className="w-full h-full" />
            </a>

            <a
              href="#top"
              className="flex items-center font-medium tracking-[-0.015em] text-[var(--bp-chalk)] no-underline whitespace-nowrap"
              style={{
                position: 'absolute',
                left: 'var(--r-brand-wordmark-x)',
                top: 'var(--r-brand-wordmark-y)',
                width: 'var(--r-brand-wordmark-w)',
                height: 'var(--r-brand-wordmark-h)',
                fontFamily: '"Finlandica Headline", sans-serif',
                fontSize: '2.25cqw',
                lineHeight: 1.05,
              }}
            >
              zig-anything
            </a>

            <div
              className="flex items-center font-mono font-medium text-[var(--bp-chalk-dim)] whitespace-nowrap"
              style={{
                position: 'absolute',
                left: 'var(--r-drawing-id-x)',
                top: 'var(--r-drawing-id-y)',
                width: 'var(--r-drawing-id-w)',
                height: 'var(--r-drawing-id-h)',
                fontSize: '1.16cqw',
                lineHeight: 1.05,
              }}
            >
              Drawing ID: ZA-0.16.0
            </div>

            <nav
              aria-label="Primary"
              className="flex items-center justify-between font-mono text-[var(--bp-chalk)]"
              style={{
                position: 'absolute',
                left: 'var(--r-nav-links-x)',
                top: 'var(--r-nav-links-y)',
                width: 'var(--r-nav-links-w)',
                height: 'var(--r-nav-links-h)',
                fontSize: '1.35cqw',
              }}
            >
              <a
                href="#demos"
                className="py-1 text-[var(--bp-chalk)] no-underline border-b-[1.5px] border-[var(--bp-chalk)] hover:text-[var(--bp-amber)] hover:border-[var(--bp-amber)] transition-colors"
              >
                Proof
              </a>
              <a
                href="#gate"
                className="py-1 text-[var(--bp-chalk-dim)] no-underline hover:text-[var(--bp-amber)] transition-colors"
              >
                Gate
              </a>
              <a
                href="#languages"
                className="py-1 text-[var(--bp-chalk-dim)] no-underline hover:text-[var(--bp-amber)] transition-colors"
              >
                Languages
              </a>
              <a
                href="#commands"
                className="py-1 text-[var(--bp-chalk-dim)] no-underline hover:text-[var(--bp-amber)] transition-colors"
              >
                Commands
              </a>
              <a
                href="https://github.com/ctdoteam1110/Zig-anything"
                target="_blank"
                rel="noreferrer"
                className="py-1 text-[var(--bp-chalk-dim)] no-underline hover:text-[var(--bp-amber)] transition-colors"
              >
                GitHub
              </a>
            </nav>

            {/* Seal Plate */}
            <img
              src="./assets/plates/verified-seal.png"
              alt="14/14 Verified seal"
              style={{
                position: 'absolute',
                left: 'var(--r-verified-seal-x)',
                top: 'var(--r-verified-seal-y)',
                width: 'var(--r-verified-seal-w)',
                height: 'var(--r-verified-seal-h)',
                objectFit: 'cover',
              }}
            />

            {/* Horizontal 5-stage Schematic Plate */}
            <img
              src="./assets/plates/flow-schematic-plate.png"
              alt="Verification flow schematic from Original Code to SHA-256 Lock, src/port.zig, 14/14 Gate PASS, and Reversible Kill Switch"
              style={{
                position: 'absolute',
                left: 'var(--r-flow-schematic-plate-x)',
                top: 'var(--r-flow-schematic-plate-y)',
                width: 'var(--r-flow-schematic-plate-w)',
                height: 'var(--r-flow-schematic-plate-h)',
                objectFit: 'cover',
              }}
            />

            {/* Schematic Stage Labels */}
            <div
              className="flex items-center justify-center font-mono text-[var(--bp-chalk)] text-center whitespace-nowrap"
              style={{
                position: 'absolute',
                left: 'var(--r-node-original-x)',
                top: 'var(--r-node-original-y)',
                width: 'var(--r-node-original-w)',
                height: 'var(--r-node-original-h)',
                fontSize: '1.42cqw',
                lineHeight: 1.05,
              }}
            >
              Original Code
            </div>

            <div
              className="flex flex-col items-center justify-center font-mono text-[var(--bp-chalk)] text-center whitespace-nowrap"
              style={{
                position: 'absolute',
                left: 'var(--r-node-record-x)',
                top: 'var(--r-node-record-y)',
                width: 'var(--r-node-record-w)',
                height: 'var(--r-node-record-h)',
                fontSize: '1.36cqw',
                lineHeight: 1.24,
              }}
            >
              <span>cases.jsonl</span>
              <span>SHA-256 Lock</span>
            </div>

            <div
              className="flex items-center justify-center font-mono text-[var(--bp-chalk)] text-center whitespace-nowrap"
              style={{
                position: 'absolute',
                left: 'var(--r-node-port-x)',
                top: 'var(--r-node-port-y)',
                width: 'var(--r-node-port-w)',
                height: 'var(--r-node-port-h)',
                fontSize: '1.44cqw',
                lineHeight: 1.05,
              }}
            >
              src/port.zig
            </div>

            <a
              href="#gate"
              className="bp-schematic-hit flex flex-col items-center justify-center font-mono text-[var(--bp-chalk)] text-center whitespace-nowrap tracking-[-0.025em]"
              style={{
                position: 'absolute',
                left: 'var(--r-node-gate-x)',
                top: 'var(--r-node-gate-y)',
                width: 'var(--r-node-gate-w)',
                height: 'var(--r-node-gate-h)',
                fontSize: '1.40cqw',
                lineHeight: 1.22,
              }}
            >
              <span className="bp-hit-primary">14/14 Gate</span>
              <span className="text-[var(--bp-cyan)] font-medium bp-hit-metric">PASS</span>
            </a>

            <div
              className="flex flex-col items-center justify-center font-mono text-[var(--bp-chalk)] text-center whitespace-nowrap"
              style={{
                position: 'absolute',
                left: 'var(--r-node-switch-x)',
                top: 'var(--r-node-switch-y)',
                width: 'var(--r-node-switch-w)',
                height: 'var(--r-node-switch-h)',
                fontSize: '1.36cqw',
                lineHeight: 1.24,
                paddingRight: '0.8cqw',
              }}
            >
              <span>Reversible</span>
              <span>Kill Switch</span>
            </div>

            {/* Interactive Verified Proof Callouts Aligned with Drop Elbows */}
            <button
              type="button"
              onClick={() => jumpToDemo('demo/fuzzy-zig')}
              className="bp-schematic-hit flex flex-col justify-center font-mono text-left whitespace-nowrap tabular-nums"
              style={{
                position: 'absolute',
                left: 'var(--r-callout-fuzzy-x)',
                top: 'var(--r-callout-fuzzy-y)',
                width: 'var(--r-callout-fuzzy-w)',
                height: 'var(--r-callout-fuzzy-h)',
                fontSize: '1.26cqw',
                lineHeight: 1.3,
                paddingLeft: '1.05cqw',
                paddingTop: '0.35cqw',
              }}
            >
              <span className="text-[var(--bp-chalk)] bp-hit-primary">demo/fuzzy-zig</span>
              <span className="text-[var(--bp-cyan)] bp-hit-metric">40/40 exact</span>
            </button>

            <button
              type="button"
              onClick={() => jumpToDemo('demo/colorsys-zig')}
              className="bp-schematic-hit flex flex-col justify-center font-mono text-left whitespace-nowrap tabular-nums"
              style={{
                position: 'absolute',
                left: 'var(--r-callout-colorsys-x)',
                top: 'var(--r-callout-colorsys-y)',
                width: 'var(--r-callout-colorsys-w)',
                height: 'var(--r-callout-colorsys-h)',
                fontSize: '1.26cqw',
                lineHeight: 1.3,
                paddingLeft: '1.05cqw',
                paddingTop: '0.35cqw',
              }}
            >
              <span className="text-[var(--bp-chalk)] bp-hit-primary">demo/colorsys-zig</span>
              <span className="text-[var(--bp-cyan)] bp-hit-metric">80/80 exact</span>
            </button>

            <button
              type="button"
              onClick={() => jumpToDemo('demo/c-math-zig')}
              className="bp-schematic-hit flex flex-col justify-center font-mono text-left whitespace-nowrap tabular-nums"
              style={{
                position: 'absolute',
                left: 'var(--r-callout-cmath-x)',
                top: 'var(--r-callout-cmath-y)',
                width: 'var(--r-callout-cmath-w)',
                height: 'var(--r-callout-cmath-h)',
                fontSize: '1.26cqw',
                lineHeight: 1.3,
                paddingLeft: '1.05cqw',
                paddingTop: '0.35cqw',
              }}
            >
              <span className="text-[var(--bp-chalk)] bp-hit-primary">demo/c-math-zig</span>
              <span className="text-[var(--bp-cyan)] bp-hit-metric">80/80 0-ULP</span>
            </button>

            <button
              type="button"
              onClick={() => jumpToTranscript('selftest')}
              className="bp-schematic-hit flex flex-col justify-center font-mono text-left whitespace-nowrap tabular-nums"
              style={{
                position: 'absolute',
                left: 'var(--r-callout-selftest-x)',
                top: 'var(--r-callout-selftest-y)',
                width: 'var(--r-callout-selftest-w)',
                height: 'var(--r-callout-selftest-h)',
                fontSize: '1.26cqw',
                lineHeight: 1.3,
                paddingLeft: '1.05cqw',
                paddingTop: '0.35cqw',
              }}
            >
              <span className="text-[var(--bp-chalk)] bp-hit-primary">selftest</span>
              <span className="text-[var(--bp-cyan)] bp-hit-metric">38/38 caught</span>
            </button>

            {/* Lower Left Display Headline + Proof Copy */}
            <h1
              className="font-display font-bold uppercase text-[var(--bp-chalk)] m-0 tracking-[0.012em]"
              style={{
                position: 'absolute',
                left: 'var(--r-hero-headline-x)',
                top: 'var(--r-hero-headline-y)',
                width: 'var(--r-hero-headline-w)',
                height: 'var(--r-hero-headline-h)',
                fontSize: '3.6337cqw',
                lineHeight: 1.02,
              }}
            >
              PORT TO ZIG.
              <br />
              PROVE BEHAVIOR MATCHES.
            </h1>

            <p
              className="font-mono text-[var(--bp-chalk-dim)] m-0"
              style={{
                position: 'absolute',
                left: 'var(--r-hero-body-x)',
                top: 'var(--r-hero-body-y)',
                width: 'var(--r-hero-body-w)',
                height: 'var(--r-hero-body-h)',
                fontSize: '1.34cqw',
                lineHeight: 1.48,
              }}
            >
              Records exact TypeScript, Python, or C behavior into cases.jsonl and gates single-file src/port.zig
              through 14 anti-cheat checks. Zero-Cargo local verification in pure Zig 0.16.0.
            </p>

            <a
              href="https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/SKILL.md"
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-end font-mono font-medium text-[var(--bp-chalk)] hover:text-[var(--bp-amber)] transition-colors whitespace-nowrap"
              style={{
                position: 'absolute',
                left: 'var(--r-hero-secondary-link-x)',
                top: 'var(--r-hero-secondary-link-y)',
                width: 'var(--r-hero-secondary-link-w)',
                height: 'var(--r-hero-secondary-link-h)',
                fontSize: '1.30cqw',
                lineHeight: 1.05,
                paddingLeft: '0.58cqw',
                paddingBottom: '0.07cqw',
              }}
            >
              <span className="inline-flex items-center gap-[0.55cqw] border-b-[1.5px] border-current pb-[0.16cqw]">
                <span>Agent Skill Guide</span>
                <ArrowRightSvg className="w-[1.35cqw] h-[0.8cqw] shrink-0" />
              </span>
            </a>

            {/* Lower Right Architectural Title Block (Quickstart + Download Release) */}
            <div
              style={{
                position: 'absolute',
                left: 'var(--r-title-block-x)',
                top: 'var(--r-title-block-y)',
                width: 'var(--r-title-block-w)',
                height: 'var(--r-title-block-h)',
              }}
              className="flex flex-col"
            >
              <div className="w-full flex items-end" style={{ height: '14.5%' }}>
                <div
                  className="h-full bg-[var(--bp-panel)] border-t-[1.5px] border-l-[1.5px] border-r-[1.5px] border-[var(--bp-line)]"
                  style={{ width: '63.5%' }}
                />
                <div
                  className="h-[36%] bg-[var(--bp-panel)] border-t-[1.5px] border-[var(--bp-line)]"
                  style={{ width: '8.5%' }}
                />
                <div
                  className="h-full bg-[var(--bp-panel)] border-t-[1.5px] border-l-[1.5px] border-r-[1.5px] border-[var(--bp-line)]"
                  style={{ width: '28%' }}
                />
              </div>
              <div className="w-full flex-1 bg-[var(--bp-panel)] border-[1.5px] border-[var(--bp-line)]" />
            </div>

            <div
              className="flex items-center font-mono font-medium text-[var(--bp-chalk)] whitespace-nowrap px-[0.4cqw]"
              style={{
                position: 'absolute',
                left: 'var(--r-title-block-label-x)',
                top: 'var(--r-title-block-label-y)',
                width: 'var(--r-title-block-label-w)',
                height: 'var(--r-title-block-label-h)',
                fontSize: '1.24cqw',
              }}
            >
              LOCAL QUICKSTART // ZERO-CARGO
            </div>

            <div
              className="flex items-center justify-center font-mono font-semibold text-[var(--bp-chalk)] whitespace-nowrap"
              style={{
                position: 'absolute',
                left: 'var(--r-title-block-dwg-x)',
                top: 'var(--r-title-block-dwg-y)',
                width: 'var(--r-title-block-dwg-w)',
                height: 'var(--r-title-block-dwg-h)',
                fontSize: '1.16cqw',
              }}
            >
              DWG ZA-0.16.0
            </div>

            <div
              role="tablist"
              aria-label="Install methods"
              className="grid grid-cols-4 border-y border-[var(--bp-line)]"
              style={{
                position: 'absolute',
                left: 'var(--r-quickstart-tabs-x)',
                top: 'var(--r-quickstart-tabs-y)',
                width: 'var(--r-quickstart-tabs-w)',
                height: 'var(--r-quickstart-tabs-h)',
              }}
            >
              {INSTALL_TABS.map((tab, idx) => {
                const active = tab.id === installId;
                return (
                  <button
                    key={tab.id}
                    ref={(el) => {
                      heroInstallTabRefs.current[idx] = el;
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
                        heroInstallTabRefs.current[nextIdx]?.focus();
                      }
                    }}
                    className={`font-mono cursor-pointer transition-colors border-r last:border-r-0 border-[var(--bp-line-mid)] whitespace-nowrap px-1 ${
                      active
                        ? 'bg-[var(--bp-amber)] text-[var(--bp-amber-ink)] font-semibold'
                        : 'bg-[var(--bp-panel)] text-[var(--bp-chalk)] hover:bg-[var(--bp-ground)]'
                    }`}
                    style={{ fontSize: '1.08cqw' }}
                  >
                    {tab.label}
                  </button>
                );
              })}
            </div>

            <div
              id={`install-panel-${activeInstall.id}`}
              role="tabpanel"
              aria-labelledby={`install-tab-${activeInstall.id}`}
              tabIndex={0}
              className="flex items-center justify-between gap-2 pl-[1.45cqw] pr-[0.7cqw] rounded-[6px] border-[1.5px] border-[#B6CBE0] bg-[#08243A]"
              style={{
                position: 'absolute',
                left: 'var(--r-quickstart-cmd-x)',
                top: 'var(--r-quickstart-cmd-y)',
                width: 'var(--r-quickstart-cmd-w)',
                height: 'var(--r-quickstart-cmd-h)',
              }}
            >
              <code
                className="font-mono font-normal text-[var(--bp-chalk)] truncate tracking-[0.015em]"
                style={{ fontSize: '1.46cqw' }}
              >
                {INSTALL_CMD_PREVIEWS[activeInstall.id]}
              </code>
              <button
                type="button"
                onClick={() => copyText('install', activeInstall.code)}
                aria-label={`Copy ${activeInstall.label} command snippet`}
                className="shrink-0 h-[72%] px-[0.95cqw] rounded-[4px] border-[1.5px] border-[#B6CBE0] bg-[#09273D] font-mono font-normal text-[var(--bp-chalk)] hover:border-[var(--bp-amber)] hover:text-[var(--bp-amber)] cursor-pointer transition-colors"
                style={{ fontSize: '1.38cqw' }}
              >
                {copiedKey === 'install' ? 'Copied' : copiedKey === 'error' ? 'Failed' : 'Copy'}
              </button>
              <span className="sr-only" aria-live="polite">
                {copiedKey === 'install' ? 'Copied command snippet to clipboard' : ''}
              </span>
            </div>

            <a
              href="https://github.com/ctdoteam1110/Zig-anything/releases/tag/v0.1.0"
              target="_blank"
              rel="noreferrer"
              className="flex items-center justify-center rounded-[9px] bg-[var(--bp-amber)] hover:bg-[var(--bp-amber-hover)] text-[#0E1721] font-mono font-normal no-underline transition-colors"
              style={{
                position: 'absolute',
                left: 'var(--r-primary-cta-x)',
                top: 'var(--r-primary-cta-y)',
                width: 'var(--r-primary-cta-w)',
                height: 'var(--r-primary-cta-h)',
                fontFamily: '"Iosevka Charon Mono", monospace',
                fontSize: '1.44cqw',
              }}
            >
              Download Release v0.1.0
            </a>

            {/* Fold Section 02 Boundary Strip */}
            <div
              aria-hidden="true"
              className="border-t-[1.5px] border-[var(--bp-line)]"
              style={{
                position: 'absolute',
                left: 'var(--r-fold-section-strip-x)',
                top: 'var(--r-fold-section-strip-y)',
                width: 'var(--r-fold-section-strip-w)',
                height: 'var(--r-fold-section-strip-h)',
              }}
            />

            <h2
              id="heading-demos"
              className="flex items-center font-mono font-medium text-[var(--bp-chalk)] m-0 whitespace-nowrap"
              style={{
                position: 'absolute',
                left: 'var(--r-fold-section-title-x)',
                top: 'var(--r-fold-section-title-y)',
                width: 'var(--r-fold-section-title-w)',
                height: 'var(--r-fold-section-title-h)',
                fontSize: '1.52cqw',
                lineHeight: 1.05,
              }}
            >
              02 // VERIFIED DEMOS
            </h2>

            <a
              href="#demos"
              aria-label="Jump to verified demos schedule"
              className="block no-underline hover:text-[var(--bp-amber)] transition-colors"
              style={{
                position: 'absolute',
                left: 'var(--r-fold-table-headers-x)',
                top: 'var(--r-fold-table-headers-y)',
                width: 'var(--r-fold-table-headers-w)',
                height: 'var(--r-fold-table-headers-h)',
                paddingTop: '0.52cqw',
              }}
            >
              <div
                className="grid h-full font-mono font-semibold text-[var(--bp-chalk)] border-t-[1.5px] border-l-[1.5px] border-r-[1.5px] border-[var(--bp-line)] bg-[var(--bp-header)]"
                style={{
                  gridTemplateColumns: '1.25fr 1.25fr 0.78fr 0.72fr',
                  fontSize: '1.16cqw',
                }}
              >
                <span className="flex items-center px-[0.75cqw] border-r border-[var(--bp-line)]">TARGET</span>
                <span className="flex items-center px-[0.75cqw] border-r border-[var(--bp-line)]">SOURCE</span>
                <span className="flex items-center px-[0.75cqw] border-r border-[var(--bp-line)]">CASES</span>
                <span className="flex items-center px-[0.75cqw]">GATE</span>
              </div>
            </a>
          </section>
        ) : (
          <section
            id="top"
            aria-label="Zig Anything orthographic verification blueprint"
            className="bp-grid-surface border-[1.5px] border-[var(--bp-line)]"
            style={{ backgroundImage: "url('./assets/plates/blueprint-grid-texture.png')" }}
          >
            {/* Mobile Top Header */}
            <header className="bg-[var(--bp-header)] border-b-[1.5px] border-[var(--bp-line)] px-4 py-3">
              <div className="flex items-center justify-between gap-2">
                <a href="#top" className="flex items-center gap-2.5 text-[var(--bp-chalk)] no-underline">
                  <BrandMarkSvg className="w-8 h-7 shrink-0" />
                  <span className="font-prose font-medium text-xl tracking-[-0.015em]">zig-anything</span>
                </a>
                <div className="flex items-center gap-2.5">
                  <span className="font-mono text-xs text-[var(--bp-chalk-dim)]">ZA-0.16.0</span>
                  <img
                    src="./assets/plates/verified-seal.png"
                    alt="14/14 Verified seal"
                    className="w-10 h-10 object-cover shrink-0"
                  />
                </div>
              </div>
              <nav aria-label="Primary" className="flex flex-wrap items-center gap-x-4 gap-y-1 mt-2 pt-2 border-t border-[var(--bp-line-soft)] font-mono text-xs">
                <a href="#demos" className="py-1.5 text-[var(--bp-chalk)] border-b border-[var(--bp-chalk)] no-underline">
                  Proof
                </a>
                <a href="#gate" className="py-1.5 text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] no-underline">
                  Gate
                </a>
                <a href="#languages" className="py-1.5 text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] no-underline">
                  Languages
                </a>
                <a href="#commands" className="py-1.5 text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] no-underline">
                  Commands
                </a>
                <a
                  href="https://github.com/ctdoteam1110/Zig-anything"
                  target="_blank"
                  rel="noreferrer"
                  className="py-1.5 text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] no-underline"
                >
                  GitHub
                </a>
              </nav>
            </header>

            <div className="px-4 py-5 space-y-4">
              <h1 className="font-display font-bold uppercase text-[var(--bp-chalk)] text-[2.25rem] leading-[1.02] tracking-[0.012em] m-0">
                PORT TO ZIG.
                <br />
                PROVE BEHAVIOR MATCHES.
              </h1>

              <p className="font-prose text-[15px] leading-[1.5] text-[var(--bp-chalk-dim)] max-w-[65ch] m-0">
                Records exact TypeScript, Python, or C behavior into{' '}
                <code className="font-mono text-[var(--bp-cyan)]">cases.jsonl</code> and gates single-file{' '}
                <code className="font-mono text-[var(--bp-cyan)]">src/port.zig</code> through 14 anti-cheat checks.
                Zero-Cargo local verification in pure Zig 0.16.0.
              </p>

              <a
                href="https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/SKILL.md"
                target="_blank"
                rel="noreferrer"
                className="inline-flex items-center gap-2 font-mono text-sm font-medium text-[var(--bp-chalk)] hover:text-[var(--bp-amber)] border-b-[1.5px] border-current pb-0.5 no-underline"
              >
                <span>Agent Skill Guide</span>
                <ArrowRightSvg className="w-4 h-3 shrink-0" />
              </a>

              {/* Mobile Architectural Title Block */}
              <div className="bg-[var(--bp-panel)] border-[1.5px] border-[var(--bp-line)]">
                <div className="flex items-center justify-between border-b-[1.5px] border-[var(--bp-line)] px-3 py-2 font-mono text-xs text-[var(--bp-chalk)]">
                  <span>LOCAL QUICKSTART // ZERO-CARGO</span>
                  <span className="font-semibold text-[var(--bp-chalk-dim)]">DWG ZA-0.16.0</span>
                </div>

                <div role="tablist" aria-label="Install methods" className="grid grid-cols-2 border-b border-[var(--bp-line)]">
                  {INSTALL_TABS.map((tab, idx) => {
                    const active = tab.id === installId;
                    return (
                      <button
                        key={tab.id}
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
                          }
                        }}
                        className={`min-h-[44px] font-mono text-xs px-2 border-r border-b border-[var(--bp-line-mid)] cursor-pointer transition-colors ${
                          active
                            ? 'bg-[var(--bp-amber)] text-[var(--bp-amber-ink)] font-semibold'
                            : 'bg-[var(--bp-panel)] text-[var(--bp-chalk)]'
                        }`}
                      >
                        {tab.label}
                      </button>
                    );
                  })}
                </div>

                <div className="p-3 space-y-2.5">
                  <div
                    id={`install-panel-${activeInstall.id}`}
                    role="tabpanel"
                    aria-labelledby={`install-tab-${activeInstall.id}`}
                    tabIndex={0}
                    className="flex items-center justify-between gap-2 pl-3 pr-2 py-1.5 rounded-[6px] border-[1.5px] border-[#B6CBE0] bg-[#08243A]"
                  >
                    <code className="font-mono text-xs text-[var(--bp-chalk)] truncate">
                      {INSTALL_CMD_PREVIEWS[activeInstall.id]}
                    </code>
                    <button
                      type="button"
                      onClick={() => copyText('install', activeInstall.code)}
                      aria-label={`Copy ${activeInstall.label} command snippet`}
                      className="shrink-0 min-h-[36px] px-3 rounded-[4px] border-[1.5px] border-[#B6CBE0] bg-[#09273D] font-mono text-xs text-[var(--bp-chalk)] cursor-pointer"
                    >
                      {copiedKey === 'install' ? 'Copied' : copiedKey === 'error' ? 'Failed' : 'Copy'}
                    </button>
                  </div>

                  <a
                    href="https://github.com/ctdoteam1110/Zig-anything/releases/tag/v0.1.0"
                    target="_blank"
                    rel="noreferrer"
                    className="flex items-center justify-center min-h-[46px] rounded-[9px] bg-[var(--bp-amber)] hover:bg-[var(--bp-amber-hover)] text-[#0E1721] font-mono text-sm font-medium no-underline transition-colors"
                  >
                    Download Release v0.1.0
                  </a>
                </div>
              </div>

              {/* Mobile 5-Stage Diazo Flow Diagram + Interactive Proof Callouts */}
              <div className="border-[1.5px] border-[var(--bp-line-mid)] bg-[var(--bp-deep)] p-3 space-y-3">
                <div className="space-y-1.5 font-mono text-xs" aria-label="Five-stage verification flow">
                  <div className="flex items-center justify-between px-2.5 py-2 border border-[var(--bp-line)] bg-[var(--bp-panel)] bp-corner-ticks">
                    <span className="text-[var(--bp-muted)] tabular-nums">01</span>
                    <span className="text-[var(--bp-chalk)] font-medium">Original Code</span>
                  </div>
                  <div className="flex justify-center" aria-hidden="true">
                    <svg viewBox="0 0 12 12" className="w-3 h-3 text-[var(--bp-line)]" fill="none">
                      <path d="M6 1V10M2 6.5L6 10.5L10 6.5" stroke="currentColor" strokeWidth="1.4" strokeLinecap="square" />
                    </svg>
                  </div>
                  <div className="flex items-center justify-between px-2.5 py-2 border border-[var(--bp-line)] bg-[var(--bp-panel)] bp-corner-ticks">
                    <span className="text-[var(--bp-muted)] tabular-nums">02</span>
                    <span className="text-[var(--bp-chalk)] font-medium">cases.jsonl · SHA-256 Lock</span>
                  </div>
                  <div className="flex justify-center" aria-hidden="true">
                    <svg viewBox="0 0 12 12" className="w-3 h-3 text-[var(--bp-line)]" fill="none">
                      <path d="M6 1V10M2 6.5L6 10.5L10 6.5" stroke="currentColor" strokeWidth="1.4" strokeLinecap="square" />
                    </svg>
                  </div>
                  <div className="flex items-center justify-between px-2.5 py-2 border border-[var(--bp-line)] bg-[var(--bp-panel)] bp-corner-ticks">
                    <span className="text-[var(--bp-muted)] tabular-nums">03</span>
                    <span className="text-[var(--bp-chalk)] font-medium">src/port.zig</span>
                  </div>
                  <div className="flex justify-center" aria-hidden="true">
                    <svg viewBox="0 0 12 12" className="w-3 h-3 text-[var(--bp-line)]" fill="none">
                      <path d="M6 1V10M2 6.5L6 10.5L10 6.5" stroke="currentColor" strokeWidth="1.4" strokeLinecap="square" />
                    </svg>
                  </div>
                  <a
                    href="#gate"
                    className="flex items-center justify-between px-2.5 py-2 border border-[var(--bp-cyan)] bg-[var(--bp-panel)] bp-corner-ticks no-underline"
                  >
                    <span className="text-[var(--bp-muted)] tabular-nums">04</span>
                    <span className="text-[var(--bp-chalk)] font-medium">
                      14/14 Gate <span className="text-[var(--bp-cyan)] font-semibold">PASS</span>
                    </span>
                  </a>
                  <div className="flex justify-center" aria-hidden="true">
                    <svg viewBox="0 0 12 12" className="w-3 h-3 text-[var(--bp-line)]" fill="none">
                      <path d="M6 1V10M2 6.5L6 10.5L10 6.5" stroke="currentColor" strokeWidth="1.4" strokeLinecap="square" />
                    </svg>
                  </div>
                  <div className="flex items-center justify-between px-2.5 py-2 border border-[var(--bp-line)] bg-[var(--bp-panel)] bp-corner-ticks">
                    <span className="text-[var(--bp-muted)] tabular-nums">05</span>
                    <span className="text-[var(--bp-chalk)] font-medium">Reversible Kill Switch</span>
                  </div>
                </div>

                <div className="grid grid-cols-2 gap-2 font-mono text-xs tabular-nums pt-1 border-t border-[var(--bp-line-soft)]">
                  <button
                    type="button"
                    onClick={() => jumpToDemo('demo/fuzzy-zig')}
                    className="text-left p-2 border border-[var(--bp-line-soft)] bg-[var(--bp-panel)] text-[var(--bp-chalk)] cursor-pointer"
                  >
                    <span className="block truncate">demo/fuzzy-zig</span>
                    <span className="block text-[var(--bp-cyan)]">40/40 exact</span>
                  </button>
                  <button
                    type="button"
                    onClick={() => jumpToDemo('demo/colorsys-zig')}
                    className="text-left p-2 border border-[var(--bp-line-soft)] bg-[var(--bp-panel)] text-[var(--bp-chalk)] cursor-pointer"
                  >
                    <span className="block truncate">demo/colorsys-zig</span>
                    <span className="block text-[var(--bp-cyan)]">80/80 exact</span>
                  </button>
                  <button
                    type="button"
                    onClick={() => jumpToDemo('demo/c-math-zig')}
                    className="text-left p-2 border border-[var(--bp-line-soft)] bg-[var(--bp-panel)] text-[var(--bp-chalk)] cursor-pointer"
                  >
                    <span className="block truncate">demo/c-math-zig</span>
                    <span className="block text-[var(--bp-cyan)]">80/80 0-ULP</span>
                  </button>
                  <button
                    type="button"
                    onClick={() => jumpToTranscript('selftest')}
                    className="text-left p-2 border border-[var(--bp-line-soft)] bg-[var(--bp-panel)] text-[var(--bp-chalk)] cursor-pointer"
                  >
                    <span className="block truncate">selftest</span>
                    <span className="block text-[var(--bp-cyan)]">38/38 caught</span>
                  </button>
                </div>
              </div>
            </div>
          </section>
        )}

        {/* Below-the-Fold Unified Diazo Blueprint Sheet Body */}
        <div
          className="bp-grid-surface bp-sheet-frame"
          style={{ backgroundImage: "url('./assets/plates/blueprint-grid-texture.png')" }}
        >
          {/* Left Coordinate Rail (Desktop) */}
          <div aria-hidden="true" className="hidden min-[900px]:flex flex-col justify-between py-6 bp-rail-left">
            {SHEET_ROW_ZONES.map((r) => (
              <span
                key={`sl-${r}`}
                className="flex-1 bp-row-tick flex items-center justify-center font-mono text-xs text-[var(--bp-chalk)] pr-[20%]"
              >
                {r}
              </span>
            ))}
          </div>

          <div className="min-w-0">
            {/* 02 // VERIFIED DEMOS & FULL QUICKSTART */}
            <section id="demos" aria-labelledby="heading-demos" className="scroll-mt-4">
              {!isDesktop ? (
                <div className="bp-station-bar">
                  <h2
                    id="heading-demos"
                    className="font-mono font-medium text-base sm:text-lg text-[var(--bp-chalk)] tracking-wide m-0"
                  >
                    02 // VERIFIED DEMOS &amp; QUICKSTART
                  </h2>
                  <span className="font-mono text-xs text-[var(--bp-cyan)] tabular-nums">
                    4 LOCAL PROOFS · 200 RECORDED CASES · 250 HELD-OUT INPUTS
                  </span>
                </div>
              ) : null}

              <div className={isDesktop ? 'px-6 pb-6 pt-3 space-y-6' : 'p-4 sm:p-6 space-y-6'}>
                {/* Desktop Verified Schedule Table */}
                <div className="hidden md:block border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] overflow-x-auto">
                  <table className="w-full border-collapse text-left font-mono text-xs sm:text-sm tabular-nums">
                    <thead>
                      <tr className="bg-[var(--bp-header)] border-b-[1.5px] border-[var(--bp-line)] text-[var(--bp-chalk)]">
                        <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">TARGET</th>
                        <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">SOURCE</th>
                        <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">BRIDGE</th>
                        <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">RECORDED</th>
                        <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">HELD-OUT</th>
                        <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">GATE</th>
                        <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">SINGLE-CALL NOTE</th>
                        <th className="px-3.5 py-3 font-semibold">ARTIFACTS</th>
                      </tr>
                    </thead>
                    <tbody>
                      {VERIFIED_DEMOS.map((demo) => {
                        const isHi = highlightedDemo === demo.repoPath;
                        return (
                          <tr
                            key={isHi ? `${demo.repoPath}-${demoTraceTick}` : demo.repoPath}
                            className={`border-b border-[var(--bp-line-soft)] ${
                              isHi ? 'bp-row-highlight bp-trace-active' : 'hover:bg-[rgba(125,211,252,0.06)]'
                            }`}
                          >
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] font-semibold text-[var(--bp-chalk)]">
                              {demo.repoPath}
                            </td>
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-chalk-dim)]">
                              {demo.source}
                            </td>
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-chalk-dim)]">
                              {demo.bridge}
                            </td>
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-cyan)]">
                              {demo.recorded}
                            </td>
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-cyan)]">
                              {demo.heldOut}
                            </td>
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-ok)] font-semibold">
                              {demo.gate}
                            </td>
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-muted)]">
                              {demo.singleCallNote}
                            </td>
                            <td className="px-3.5 py-3 whitespace-nowrap">
                              <div className="flex items-center gap-3">
                                <a
                                  href={demo.reportUrl}
                                  target="_blank"
                                  rel="noreferrer"
                                  className="text-[var(--bp-amber)] hover:text-[var(--bp-amber-hover)] underline underline-offset-4"
                                >
                                  REPORT.md
                                </a>
                                <a
                                  href={demo.cardUrl}
                                  target="_blank"
                                  rel="noreferrer"
                                  className="text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] underline underline-offset-4"
                                >
                                  card.svg
                                </a>
                              </div>
                            </td>
                          </tr>
                        );
                      })}
                      <tr className="hover:bg-[rgba(125,211,252,0.06)]">
                        <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] font-semibold text-[var(--bp-chalk)]">
                          zig-anything selftest
                        </td>
                        <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-chalk-dim)]">
                          TS, Python, C (13 planted fault classes)
                        </td>
                        <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-chalk-dim)]">
                          WASM + Host C ABI + zig cc
                        </td>
                        <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-cyan)]">
                          38/38 caught
                        </td>
                        <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-cyan)]">
                          0 unexpected
                        </td>
                        <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-ok)] font-semibold">
                          14/14 PASS
                        </td>
                        <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-muted)]">
                          Deterministic tamper catchers
                        </td>
                        <td className="px-3.5 py-3 whitespace-nowrap">
                          <button
                            type="button"
                            onClick={() => jumpToTranscript('selftest')}
                            className="font-mono text-xs text-[var(--bp-amber)] hover:text-[var(--bp-amber-hover)] underline underline-offset-4 bg-transparent border-0 p-0 cursor-pointer"
                          >
                            View transcript -&gt;
                          </button>
                        </td>
                      </tr>
                    </tbody>
                  </table>
                </div>

                {/* Mobile Verified Schedule Blocks */}
                <div className="md:hidden space-y-3">
                  {VERIFIED_DEMOS.map((demo) => {
                    const isHi = highlightedDemo === demo.repoPath;
                    return (
                      <article
                        key={isHi ? `mob-${demo.repoPath}-${demoTraceTick}` : `mob-${demo.repoPath}`}
                        className={`border-[1.5px] border-[var(--bp-line)] p-3.5 space-y-2 font-mono text-xs tabular-nums ${
                          isHi ? 'bp-row-highlight bp-trace-active' : 'bg-[var(--bp-panel)]'
                        }`}
                      >
                        <div className="flex items-center justify-between gap-2 pb-2 border-b border-[var(--bp-line-soft)]">
                          <span className="font-semibold text-sm text-[var(--bp-chalk)]">{demo.repoPath}</span>
                          <span className="text-[var(--bp-ok)] font-semibold">{demo.gate}</span>
                        </div>
                        <div className="text-[var(--bp-chalk-dim)]">{demo.source}</div>
                        <div className="text-[var(--bp-muted)]">{demo.bridge}</div>
                        <div className="flex flex-wrap gap-x-4 gap-y-1 text-[var(--bp-cyan)]">
                          <span>Recorded: {demo.recorded}</span>
                          <span>Held-out: {demo.heldOut}</span>
                        </div>
                        <div className="text-[var(--bp-muted)]">{demo.singleCallNote}</div>
                        <div className="flex items-center gap-4 pt-1">
                          <a
                            href={demo.reportUrl}
                            target="_blank"
                            rel="noreferrer"
                            className="py-1 text-[var(--bp-amber)] underline underline-offset-4"
                          >
                            REPORT.md
                          </a>
                          <a
                            href={demo.cardUrl}
                            target="_blank"
                            rel="noreferrer"
                            className="py-1 text-[var(--bp-chalk-dim)] underline underline-offset-4"
                          >
                            card.svg
                          </a>
                        </div>
                      </article>
                    );
                  })}
                  <article className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] p-3.5 space-y-2 font-mono text-xs tabular-nums">
                    <div className="flex items-center justify-between gap-2 pb-2 border-b border-[var(--bp-line-soft)]">
                      <span className="font-semibold text-sm text-[var(--bp-chalk)]">zig-anything selftest</span>
                      <span className="text-[var(--bp-ok)] font-semibold">14/14 PASS</span>
                    </div>
                    <div className="text-[var(--bp-chalk-dim)]">TS, Python, C (13 planted fault classes)</div>
                    <div className="text-[var(--bp-cyan)]">38/38 caught · 0 unexpected</div>
                    <button
                      type="button"
                      onClick={() => jumpToTranscript('selftest')}
                      className="min-h-[36px] text-[var(--bp-amber)] underline underline-offset-4 bg-transparent border-0 p-0 cursor-pointer"
                    >
                      View transcript -&gt;
                    </button>
                  </article>
                </div>

                {/* Honest Batch-Overhead Note */}
                <div className="border-[1.5px] border-[var(--bp-line-mid)] bg-[var(--bp-deep)] px-4 py-3.5 flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                  <p className="font-prose text-sm sm:text-base text-[var(--bp-chalk-dim)] max-w-[70ch] m-0">
                    Measured per-call marshaling across Node WASM / Python ctypes / C JSON wrappers costs{' '}
                    <span className="font-mono text-[var(--bp-chalk)] tabular-nums">0.02x–0.36x</span> on trivial
                    single invocations. Run <code className="font-mono text-[var(--bp-cyan)]">zig-anything profile</code>{' '}
                    and expose <code className="font-mono text-[var(--bp-cyan)]">--batch</code> entry points when porting
                    inner loops.
                  </p>
                  {highlightedDemo ? (
                    <button
                      type="button"
                      onClick={() => setHighlightedDemo(null)}
                      className="shrink-0 min-h-[36px] px-3 border border-[var(--bp-line-mid)] bg-[var(--bp-panel)] font-mono text-xs text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] cursor-pointer"
                    >
                      Clear highlight
                    </button>
                  ) : null}
                </div>

                {/* Full Quickstart Command Block */}
                <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)]">
                  <div className="flex flex-wrap items-center justify-between gap-3 px-4 py-2.5 border-b-[1.5px] border-[var(--bp-line)] bg-[var(--bp-header)]">
                    <span className="font-mono text-xs sm:text-sm font-medium text-[var(--bp-chalk)]">
                      COMPLETE COMMAND SHEET // {activeInstall.label.toUpperCase()}
                    </span>
                    <div role="tablist" aria-label="Full quickstart commands" className="flex flex-wrap gap-1.5">
                      {INSTALL_TABS.map((tab, idx) => {
                        const active = tab.id === installId;
                        return (
                          <button
                            key={`full-${tab.id}`}
                            ref={(el) => {
                              fullInstallTabRefs.current[idx] = el;
                            }}
                            type="button"
                            role="tab"
                            aria-selected={active}
                            tabIndex={active ? 0 : -1}
                            onClick={() => setInstallId(tab.id)}
                            onKeyDown={(e) => {
                              const nextIdx = nextTabIndex(e, idx, INSTALL_TABS.length);
                              if (nextIdx !== null) {
                                e.preventDefault();
                                setInstallId(INSTALL_TABS[nextIdx].id);
                                fullInstallTabRefs.current[nextIdx]?.focus();
                              }
                            }}
                            className={`min-h-[36px] px-3 font-mono text-xs border border-[var(--bp-line-mid)] cursor-pointer bp-ease ${
                              active
                                ? 'bg-[var(--bp-amber)] text-[var(--bp-amber-ink)] font-semibold border-[var(--bp-amber)]'
                                : 'bg-[var(--bp-deep)] text-[var(--bp-chalk)] hover:border-[var(--bp-amber)]'
                            }`}
                          >
                            {tab.label}
                          </button>
                        );
                      })}
                    </div>
                  </div>

                  <div className="p-4 space-y-3">
                    <div className="flex flex-wrap items-center justify-between gap-3">
                      <p className="font-prose text-sm sm:text-base text-[var(--bp-chalk-dim)] max-w-[70ch] m-0">
                        {activeInstall.note}
                      </p>
                      <button
                        type="button"
                        onClick={() => copyText('full-install', activeInstall.code)}
                        className="min-h-[40px] px-4 rounded-[4px] border-[1.5px] border-[#B6CBE0] bg-[#09273D] font-mono text-xs text-[var(--bp-chalk)] hover:border-[var(--bp-amber)] hover:text-[var(--bp-amber)] cursor-pointer bp-ease"
                      >
                        {copiedKey === 'full-install' ? 'Copied' : 'Copy full snippet'}
                      </button>
                    </div>
                    <pre className="m-0 p-3.5 bg-[var(--bp-deep)] border border-[var(--bp-line-mid)] font-mono text-xs sm:text-sm text-[var(--bp-chalk)] overflow-x-auto leading-relaxed">
                      <code>{activeInstall.code}</code>
                    </pre>
                  </div>
                </div>
              </div>
            </section>

            {/* 03 // VERIFICATION TRANSCRIPTS */}
            <section id="proof-transcripts" aria-labelledby="heading-transcripts" className="scroll-mt-4">
              <div className="bp-station-bar">
                <h2
                  id="heading-transcripts"
                  className="font-mono font-medium text-base sm:text-lg text-[var(--bp-chalk)] tracking-wide m-0"
                >
                  03 // VERIFICATION TRANSCRIPTS
                </h2>
                <span className="font-mono text-xs text-[var(--bp-chalk-dim)]">
                  REAL CLI OUTPUTS · NO MOCKS
                </span>
              </div>

              <div className="p-4 sm:p-6">
                <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)]">
                  <div
                    role="tablist"
                    aria-label="Verification proof transcripts"
                    className="grid grid-cols-1 sm:grid-cols-3 border-b-[1.5px] border-[var(--bp-line)]"
                  >
                    {BENCH_TRANSCRIPTS.map((tab, idx) => {
                      const active = tab.id === transcriptId;
                      return (
                        <button
                          key={tab.id}
                          ref={(el) => {
                            transcriptTabRefs.current[idx] = el;
                          }}
                          id={`transcript-tab-${tab.id}`}
                          type="button"
                          role="tab"
                          aria-selected={active}
                          aria-controls={`transcript-panel-${tab.id}`}
                          tabIndex={active ? 0 : -1}
                          onClick={() => setTranscriptId(tab.id)}
                          onKeyDown={(e) => {
                            const nextIdx = nextTabIndex(e, idx, BENCH_TRANSCRIPTS.length);
                            if (nextIdx !== null) {
                              e.preventDefault();
                              setTranscriptId(BENCH_TRANSCRIPTS[nextIdx].id);
                              transcriptTabRefs.current[nextIdx]?.focus();
                            }
                          }}
                          className={`min-h-[44px] px-4 py-2.5 text-left font-mono text-xs sm:text-sm border-b sm:border-b-0 sm:border-r last:border-b-0 last:border-r-0 border-[var(--bp-line-mid)] cursor-pointer bp-ease flex items-center justify-between gap-2 ${
                            active
                              ? 'bg-[var(--bp-amber)] text-[var(--bp-amber-ink)] font-semibold'
                              : 'bg-[var(--bp-header)] text-[var(--bp-chalk)] hover:bg-[var(--bp-ground)]'
                          }`}
                        >
                          <span>{tab.label}</span>
                          <span className={`text-[11px] truncate ${active ? 'text-[var(--bp-amber-ink)]' : 'text-[var(--bp-muted)]'}`}>
                            {tab.id === 'gate' ? '80/80 + 100' : tab.id === 'selftest' ? '38/38' : '0-ULP'}
                          </span>
                        </button>
                      );
                    })}
                  </div>

                  <div
                    id={`transcript-panel-${activeTranscript.id}`}
                    role="tabpanel"
                    aria-labelledby={`transcript-tab-${activeTranscript.id}`}
                    tabIndex={0}
                    className="p-4 space-y-3"
                  >
                    <div className="flex flex-wrap items-center justify-between gap-3">
                      <p className="font-prose text-sm sm:text-base text-[var(--bp-chalk-dim)] m-0">
                        {activeTranscript.summary}
                      </p>
                      <button
                        type="button"
                        onClick={() => copyText('transcript-cmd', activeTranscript.cmd)}
                        className="min-h-[38px] px-3.5 rounded-[4px] border-[1.5px] border-[#B6CBE0] bg-[#09273D] font-mono text-xs text-[var(--bp-chalk)] hover:border-[var(--bp-amber)] hover:text-[var(--bp-amber)] cursor-pointer bp-ease"
                      >
                        {copiedKey === 'transcript-cmd' ? 'Copied command' : 'Copy command'}
                      </button>
                    </div>

                    <div
                      key={`tx-${activeTranscript.id}-${transcriptTraceTick}`}
                      className={`bg-[var(--bp-deep)] border border-[var(--bp-line-mid)] p-3.5 font-mono text-xs sm:text-[13px] overflow-x-auto space-y-1 bp-corner-ticks ${
                        transcriptTraceTick > 0 ? 'bp-trace-active' : ''
                      }`}
                    >
                      <div className="text-[var(--bp-cyan)] pb-2 mb-2 border-b border-[var(--bp-line-soft)] whitespace-pre-wrap break-words sm:whitespace-pre">
                        $ {activeTranscript.cmd}
                      </div>
                      {activeTranscript.lines.map((line, i) => {
                        let tagColor = 'text-[var(--bp-chalk-dim)]';
                        if (line.tag === 'PASS') tagColor = 'text-[var(--bp-ok)]';
                        else if (line.tag === 'CAUGHT') tagColor = 'text-[var(--bp-amber)]';
                        else if (line.tag === 'DIFF') tagColor = 'text-[var(--bp-fail)]';
                        else if (line.tag === 'FIX') tagColor = 'text-[var(--bp-cyan)]';
                        return (
                          <div key={i} className="whitespace-pre-wrap break-words sm:whitespace-pre leading-relaxed">
                            {line.tag ? (
                              <span className={`font-semibold mr-2 ${tagColor}`}>[{line.tag}]</span>
                            ) : null}
                            <span className="text-[var(--bp-chalk)]">{line.text}</span>
                          </div>
                        );
                      })}
                    </div>
                  </div>
                </div>
              </div>
            </section>

            {/* 04 // 14-POINT ANTI-CHEAT GATE */}
            <section id="gate" aria-labelledby="heading-gate" className="scroll-mt-4">
              <div className="bp-station-bar">
                <h2
                  id="heading-gate"
                  className="font-mono font-medium text-base sm:text-lg text-[var(--bp-chalk)] tracking-wide m-0"
                >
                  04 // 14-POINT ANTI-CHEAT GATE
                </h2>
                <span className="font-mono text-xs text-[var(--bp-cyan)] tabular-nums">
                  ACTIVE CHECK: {String(activeGateCheck.index).padStart(2, '0')} / 14 ({activeGateCheck.name})
                </span>
              </div>

              <div className="p-4 sm:p-6 space-y-5">
                <p className="font-prose text-sm sm:text-base text-[var(--bp-chalk-dim)] max-w-[70ch] m-0">
                  Every ported module compiles single-file <code className="font-mono text-[var(--bp-cyan)]">src/port.zig</code>{' '}
                  against these 14 enforced hygiene, anti-tamper, and live held-out checks before callers are switched on.
                </p>

                <div className="grid grid-cols-1 lg:grid-cols-[1.15fr_0.85fr] gap-5 items-start">
                  {/* Left: 14 Grouped Gate Check Selectors */}
                  <div className="space-y-4">
                    {GATE_GROUPS.map((group) => {
                      const items = GATE_CHECKS.filter((c) => c.group === group);
                      return (
                        <div key={group} className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)]">
                          <div className="px-3.5 py-2 border-b border-[var(--bp-line)] bg-[var(--bp-header)] flex items-center justify-between font-mono text-xs text-[var(--bp-chalk-dim)]">
                            <span className="font-semibold text-[var(--bp-chalk)]">{group.toUpperCase()}</span>
                            <span className="tabular-nums">{items.length} checks</span>
                          </div>
                          <div className="grid grid-cols-2 sm:grid-cols-3">
                            {items.map((check) => {
                              const selected = check.index === activeGateCheck.index;
                              return (
                                <button
                                  key={check.name}
                                  type="button"
                                  aria-pressed={selected}
                                  onClick={() => setActiveGateIndex(check.index - 1)}
                                  className={`min-h-[46px] px-3 py-2 text-left font-mono text-xs border-r border-b border-[var(--bp-line-soft)] flex items-center justify-between gap-2 cursor-pointer bp-ease ${
                                    selected
                                      ? 'bg-[var(--bp-amber)] text-[var(--bp-amber-ink)] font-semibold'
                                      : 'bg-[var(--bp-panel)] text-[var(--bp-chalk)] hover:bg-[var(--bp-ground)]'
                                  }`}
                                >
                                  <span className="truncate">{check.name}</span>
                                  <span className={`tabular-nums shrink-0 ${selected ? 'text-[var(--bp-amber-ink)]' : 'text-[var(--bp-cyan)]'}`}>
                                    {String(check.index).padStart(2, '0')}
                                  </span>
                                </button>
                              );
                            })}
                          </div>
                        </div>
                      );
                    })}
                  </div>

                  {/* Right: Diagnostic Inspector Readout */}
                  <div
                    key={activeGateCheck.index}
                    className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] bp-spec-settle bp-corner-ticks"
                  >
                    <div className="px-4 py-3 border-b-[1.5px] border-[var(--bp-line)] bg-[var(--bp-header)] flex items-center justify-between gap-3">
                      <span className="font-mono text-sm font-semibold text-[var(--bp-chalk)] tabular-nums">
                        CHECK {String(activeGateCheck.index).padStart(2, '0')} // {activeGateCheck.name}
                      </span>
                      <span className="font-mono text-xs px-2 py-0.5 border border-[var(--bp-cyan)] text-[var(--bp-cyan)]">
                        {activeGateCheck.group}
                      </span>
                    </div>

                    <div className="p-4 space-y-4">
                      <div>
                        <div className="font-mono text-xs text-[var(--bp-muted)] uppercase mb-1">Enforces</div>
                        <p className="font-prose text-sm sm:text-base text-[var(--bp-chalk)] m-0 leading-relaxed">
                          {renderInlineCode(activeGateCheck.enforces)}
                        </p>
                      </div>

                      <div>
                        <div className="font-mono text-xs text-[var(--bp-muted)] uppercase mb-1">Typical Gate Failure</div>
                        <pre className="m-0 p-3 bg-[var(--bp-deep)] border border-[var(--bp-line-soft)] font-mono text-xs text-[var(--bp-fail)] overflow-x-auto whitespace-pre-wrap break-words">
                          <code>{activeGateCheck.failureExample}</code>
                        </pre>
                      </div>

                      <div>
                        <div className="font-mono text-xs text-[var(--bp-muted)] uppercase mb-1">Selftest Proof</div>
                        <p className="font-prose text-sm text-[var(--bp-chalk-dim)] m-0 leading-relaxed">
                          {renderInlineCode(activeGateCheck.caughtBySelftest)}
                        </p>
                      </div>

                      <div className="pt-2 border-t border-[var(--bp-line-soft)] flex items-center justify-between gap-3 font-mono text-xs">
                        <button
                          type="button"
                          onClick={() => setActiveGateIndex((i) => (i - 1 + GATE_CHECKS.length) % GATE_CHECKS.length)}
                          className="min-h-[40px] px-3.5 border border-[var(--bp-line-mid)] bg-[var(--bp-deep)] text-[var(--bp-chalk)] hover:border-[var(--bp-amber)] hover:text-[var(--bp-amber)] cursor-pointer bp-ease"
                        >
                          &lt;- Prev check
                        </button>
                        <span className="text-[var(--bp-muted)] tabular-nums">
                          {String(activeGateCheck.index).padStart(2, '0')} of 14
                        </span>
                        <button
                          type="button"
                          onClick={() => setActiveGateIndex((i) => (i + 1) % GATE_CHECKS.length)}
                          className="min-h-[40px] px-3.5 border border-[var(--bp-line-mid)] bg-[var(--bp-deep)] text-[var(--bp-chalk)] hover:border-[var(--bp-amber)] hover:text-[var(--bp-amber)] cursor-pointer bp-ease"
                        >
                          Next check -&gt;
                        </button>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </section>

            {/* 05 // 6-STEP PORTING PIPELINE & LANGUAGE MATRIX */}
            <section id="languages" aria-labelledby="heading-languages" className="scroll-mt-4">
              <div className="bp-station-bar">
                <h2
                  id="heading-languages"
                  className="font-mono font-medium text-base sm:text-lg text-[var(--bp-chalk)] tracking-wide m-0"
                >
                  05 // 6-STEP PORTING PIPELINE &amp; LANGUAGE MATRIX
                </h2>
                <span className="font-mono text-xs text-[var(--bp-cyan)] tabular-nums">
                  {verifiedCount} VERIFIED · {scaffoldedCount} SCAFFOLDED TARGET GROUPS (11 LANGUAGES)
                </span>
              </div>

              <div className="p-4 sm:p-6 space-y-6">
                {/* 6-Station Calibration Strip */}
                <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)]">
                  <div className="px-4 py-2.5 border-b-[1.5px] border-[var(--bp-line)] bg-[var(--bp-header)] font-mono text-xs font-semibold text-[var(--bp-chalk)]">
                    SIX-STATION EXECUTION PIPELINE (DETERMINISTIC LOCAL LOOP)
                  </div>
                  <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-6">
                    {PIPELINE_STEPS.map((step) => (
                      <div
                        key={step.num}
                        className="p-3.5 border-b lg:border-b-0 sm:border-r last:border-b-0 last:border-r-0 border-[var(--bp-line-mid)] flex flex-col gap-2"
                      >
                        <div className="flex items-center justify-between gap-2 font-mono text-xs tabular-nums">
                          <span className="font-semibold text-[var(--bp-amber)]">{step.num}</span>
                          <span className="text-[var(--bp-cyan)]">{step.role}</span>
                        </div>
                        <div className="font-mono text-sm font-semibold text-[var(--bp-chalk)]">{step.cmd}</div>
                        <p className="font-prose text-xs sm:text-[13px] text-[var(--bp-chalk-dim)] m-0 leading-snug">
                          {step.detail}
                        </p>
                      </div>
                    ))}
                  </div>
                </div>

                {/* Language Support Controls + Schedule */}
                <div className="space-y-3">
                  <div className="flex flex-wrap items-center justify-between gap-3">
                    <div className="flex flex-wrap gap-2" role="group" aria-label="Filter languages by support tier">
                      {(
                        [
                          { id: 'all', label: `All targets (${LANGUAGES.length})` },
                          { id: 'Verified', label: `Verified (${verifiedCount})` },
                          { id: 'Scaffolded', label: `Scaffolded (${scaffoldedCount})` },
                        ] as const
                      ).map((opt) => {
                        const active = langFilter === opt.id;
                        return (
                          <button
                            key={opt.id}
                            type="button"
                            aria-pressed={active}
                            onClick={() => setLangFilter(opt.id)}
                            className={`min-h-[40px] px-3.5 font-mono text-xs border cursor-pointer bp-ease tabular-nums ${
                              active
                                ? 'bg-[var(--bp-amber)] text-[var(--bp-amber-ink)] font-semibold border-[var(--bp-amber)]'
                                : 'bg-[var(--bp-panel)] text-[var(--bp-chalk)] border-[var(--bp-line-mid)] hover:border-[var(--bp-amber)]'
                            }`}
                          >
                            {opt.label}
                          </button>
                        );
                      })}
                    </div>
                    <a
                      href="https://github.com/ctdoteam1110/Zig-anything/blob/main/docs/STATUS.md"
                      target="_blank"
                      rel="noreferrer"
                      className="font-mono text-xs text-[var(--bp-amber)] hover:text-[var(--bp-amber-hover)] underline underline-offset-4 py-1"
                    >
                      Full parity status &amp; roadmap in docs/STATUS.md -&gt;
                    </a>
                  </div>

                  {/* Desktop Language Matrix */}
                  <div className="hidden md:block border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] overflow-x-auto">
                    <table className="w-full border-collapse text-left font-mono text-xs sm:text-sm">
                      <thead>
                        <tr className="bg-[var(--bp-header)] border-b-[1.5px] border-[var(--bp-line)] text-[var(--bp-chalk)]">
                          <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">LANGUAGE</th>
                          <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">STATUS</th>
                          <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">BRIDGE ARTIFACT</th>
                          <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">HOST DRIVER</th>
                          <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">SWITCHING</th>
                          <th className="px-3.5 py-3 font-semibold">SPEC GUIDE</th>
                        </tr>
                      </thead>
                      <tbody>
                        {filteredLanguages.map((lang) => (
                          <tr
                            key={lang.name}
                            className="border-b last:border-b-0 border-[var(--bp-line-soft)] hover:bg-[rgba(125,211,252,0.06)]"
                          >
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] font-semibold text-[var(--bp-chalk)]">
                              {lang.name}
                            </td>
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)]">
                              <span
                                className={`inline-block px-2 py-0.5 text-xs border ${
                                  lang.status === 'Verified'
                                    ? 'border-[var(--bp-ok)] text-[var(--bp-ok)] bg-[var(--bp-ok-tint)]'
                                    : 'border-[var(--bp-cyan)] text-[var(--bp-cyan)]'
                                }`}
                              >
                                {lang.status}
                              </span>
                            </td>
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-chalk-dim)]">
                              {lang.bridge}
                            </td>
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-chalk-dim)]">
                              {lang.driver}
                            </td>
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-muted)]">
                              {lang.shadowEnable}
                            </td>
                            <td className="px-3.5 py-3">
                              <a
                                href={lang.guideUrl}
                                target="_blank"
                                rel="noreferrer"
                                className="text-[var(--bp-amber)] hover:text-[var(--bp-amber-hover)] underline underline-offset-4 whitespace-nowrap"
                              >
                                Guide -&gt;
                              </a>
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>

                  {/* Mobile Language Matrix Blocks */}
                  <div className="md:hidden space-y-3">
                    {filteredLanguages.map((lang) => (
                      <article
                        key={`mob-${lang.name}`}
                        className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] p-3.5 space-y-2 font-mono text-xs"
                      >
                        <div className="flex items-center justify-between gap-2 pb-2 border-b border-[var(--bp-line-soft)]">
                          <span className="font-semibold text-sm text-[var(--bp-chalk)]">{lang.name}</span>
                          <span
                            className={`px-2 py-0.5 border ${
                              lang.status === 'Verified'
                                ? 'border-[var(--bp-ok)] text-[var(--bp-ok)] bg-[var(--bp-ok-tint)]'
                                : 'border-[var(--bp-cyan)] text-[var(--bp-cyan)]'
                            }`}
                          >
                            {lang.status}
                          </span>
                        </div>
                        <div className="text-[var(--bp-chalk-dim)]">{lang.bridge}</div>
                        <div className="text-[var(--bp-muted)]">Driver: {lang.driver}</div>
                        <div className="flex items-center justify-between gap-2 pt-1">
                          <span className="text-[var(--bp-muted)]">Mode: {lang.shadowEnable}</span>
                          <a
                            href={lang.guideUrl}
                            target="_blank"
                            rel="noreferrer"
                            className="py-1 text-[var(--bp-amber)] underline underline-offset-4"
                          >
                            Guide -&gt;
                          </a>
                        </div>
                      </article>
                    ))}
                  </div>
                </div>
              </div>
            </section>

            {/* 06 // COMMAND & 32-TOOL MCP LEDGER */}
            <section id="commands" aria-labelledby="heading-commands" className="scroll-mt-4">
              <div className="bp-station-bar">
                <h2
                  id="heading-commands"
                  className="font-mono font-medium text-base sm:text-lg text-[var(--bp-chalk)] tracking-wide m-0"
                >
                  06 // COMMAND &amp; 32-TOOL MCP LEDGER
                </h2>
                <span className="font-mono text-xs text-[var(--bp-cyan)] tabular-nums" aria-live="polite">
                  SHOWING {filteredCommands.length}/{COMMANDS.length} CLI · {filteredMcpTools.length}/{MCP_TOOLS.length} MCP TOOLS
                </span>
              </div>

              <div className="p-4 sm:p-6 space-y-6">
                {/* Filter Bar + Search */}
                <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] p-3.5 space-y-3">
                  <div className="flex flex-col md:flex-row md:items-center justify-between gap-3">
                    <div className="flex flex-wrap gap-1.5" role="group" aria-label="Filter CLI commands by phase">
                      {(['all', ...PHASES] as const).map((phase) => {
                        const active = phaseFilter === phase;
                        return (
                          <button
                            key={phase}
                            type="button"
                            aria-pressed={active}
                            onClick={() => setPhaseFilter(phase)}
                            className={`min-h-[38px] px-3 font-mono text-xs border cursor-pointer bp-ease tabular-nums ${
                              active
                                ? 'bg-[var(--bp-amber)] text-[var(--bp-amber-ink)] font-semibold border-[var(--bp-amber)]'
                                : 'bg-[var(--bp-deep)] text-[var(--bp-chalk)] border-[var(--bp-line-mid)] hover:border-[var(--bp-amber)]'
                            }`}
                          >
                            {PHASE_LABELS[phase]} ({phaseCounts[phase]})
                          </button>
                        );
                      })}
                    </div>

                    <div className="flex items-center gap-2 w-full md:w-auto">
                      <label htmlFor="cmd-search" className="sr-only">
                        Search CLI commands and MCP tools
                      </label>
                      <input
                        id="cmd-search"
                        type="search"
                        value={query}
                        onChange={(e) => setQuery(e.target.value)}
                        placeholder="Filter 21 commands & 32 MCP tools..."
                        className="w-full md:w-72 min-h-[40px] px-3 rounded-[4px] border-[1.5px] border-[#B6CBE0] bg-[var(--bp-deep)] font-mono text-xs sm:text-sm text-[var(--bp-chalk)] placeholder:text-[var(--bp-muted)]"
                      />
                      {(phaseFilter !== 'all' || query.trim() !== '') ? (
                        <button
                          type="button"
                          onClick={resetCommandFilters}
                          className="shrink-0 min-h-[40px] px-3 border border-[var(--bp-line-mid)] bg-[var(--bp-header)] font-mono text-xs text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] cursor-pointer"
                        >
                          Reset
                        </button>
                      ) : null}
                    </div>
                  </div>
                </div>

                {/* CLI Commands Ledger */}
                {filteredCommands.length === 0 ? (
                  <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] p-6 text-center space-y-3">
                    <p className="font-mono text-sm text-[var(--bp-chalk-dim)] m-0">
                      No CLI commands matched filter &quot;{query.trim() || phaseFilter}&quot;.
                    </p>
                    <button
                      type="button"
                      onClick={resetCommandFilters}
                      className="min-h-[40px] px-4 rounded-[4px] border border-[var(--bp-amber)] bg-[var(--bp-amber)] text-[var(--bp-amber-ink)] font-mono text-xs font-semibold cursor-pointer"
                    >
                      Reset filters
                    </button>
                  </div>
                ) : (
                  <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] divide-y divide-[var(--bp-line-soft)]">
                    {filteredCommands.map((entry) => {
                      const copyId = `cmd-${entry.cmd}`;
                      return (
                        <div
                          key={entry.cmd}
                          className="p-3.5 sm:px-4 flex flex-col sm:flex-row sm:items-center justify-between gap-2.5 hover:bg-[rgba(125,211,252,0.06)]"
                        >
                          <div className="space-y-1 min-w-0">
                            <div className="flex flex-wrap items-center gap-2">
                              <code className="font-mono text-xs sm:text-sm font-semibold text-[var(--bp-chalk)] break-words [overflow-wrap:anywhere]">
                                {entry.cmd}
                              </code>
                              <span className="font-mono text-[11px] px-1.5 py-0.5 border border-[var(--bp-cyan)] text-[var(--bp-cyan)]">
                                {entry.phase}
                              </span>
                            </div>
                            <p className="font-prose text-xs sm:text-sm text-[var(--bp-chalk-dim)] max-w-[75ch] m-0">
                              {renderInlineCode(entry.desc)}
                            </p>
                          </div>
                          <button
                            type="button"
                            onClick={() => copyText(copyId, entry.cmd)}
                            className="self-start sm:self-center shrink-0 min-h-[36px] px-3 rounded-[4px] border border-[var(--bp-line-mid)] bg-[var(--bp-deep)] font-mono text-xs text-[var(--bp-chalk)] hover:border-[var(--bp-amber)] hover:text-[var(--bp-amber)] cursor-pointer bp-ease"
                          >
                            {copiedKey === copyId ? 'Copied' : 'Copy'}
                          </button>
                        </div>
                      );
                    })}
                  </div>
                )}

                {/* 32-Tool MCP Stdio Surface */}
                <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)]">
                  <div className="px-4 py-3 border-b-[1.5px] border-[var(--bp-line)] bg-[var(--bp-header)] flex flex-wrap items-center justify-between gap-3">
                    <div>
                      <h3 className="font-mono text-sm font-semibold text-[var(--bp-chalk)] m-0">
                        MCP STDIO SERVER // 32 EXPOSED TOOLS
                      </h3>
                    </div>
                    <div className="flex items-center gap-2">
                      <code className="font-mono text-xs text-[var(--bp-cyan)] bg-[var(--bp-deep)] px-2.5 py-1.5 border border-[var(--bp-line-soft)]">
                        zig-anything mcp
                      </code>
                      <button
                        type="button"
                        onClick={() => copyText('mcp-cmd', 'zig-anything mcp')}
                        className="min-h-[36px] px-3 rounded-[4px] border border-[var(--bp-line-mid)] bg-[var(--bp-deep)] font-mono text-xs text-[var(--bp-chalk)] hover:border-[var(--bp-amber)] hover:text-[var(--bp-amber)] cursor-pointer bp-ease"
                      >
                        {copiedKey === 'mcp-cmd' ? 'Copied' : 'Copy'}
                      </button>
                    </div>
                  </div>

                  {filteredMcpTools.length === 0 ? (
                    <div className="p-5 font-mono text-xs text-[var(--bp-muted)]">
                      No MCP tool names match &quot;{query.trim()}&quot;.
                    </div>
                  ) : (
                    <div className="p-4 grid grid-cols-2 sm:grid-cols-4 lg:grid-cols-6 gap-2">
                      {filteredMcpTools.map((tool) => (
                        <code
                          key={tool}
                          className="font-mono text-[11px] sm:text-xs px-2.5 py-2 bg-[var(--bp-deep)] border border-[var(--bp-line-soft)] text-[var(--bp-chalk)] leading-snug break-words [overflow-wrap:anywhere]"
                        >
                          {tool}
                        </code>
                      ))}
                    </div>
                  )}
                </div>
              </div>
            </section>

            {/* Footer Title Block */}
            <footer className="border-t-[1.5px] border-[var(--bp-line)] bg-[var(--bp-header)]">
              <div className="p-4 sm:p-6 grid grid-cols-1 md:grid-cols-[1.2fr_0.8fr] gap-5 items-center">
                <div className="space-y-3">
                  <div className="flex items-center gap-3">
                    <BrandMarkSvg className="w-8 h-7 shrink-0" />
                    <span className="font-prose font-medium text-lg text-[var(--bp-chalk)]">zig-anything</span>
                    <span className="font-mono text-xs text-[var(--bp-muted)]">Pure Zig 0.16.0 · Zero Cargo</span>
                  </div>
                  <div className="flex flex-wrap items-center gap-x-5 gap-y-2 font-mono text-xs">
                    <a
                      href="https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/SKILL.md"
                      target="_blank"
                      rel="noreferrer"
                      className="text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] underline underline-offset-4"
                    >
                      Agent Skill Guide
                    </a>
                    <a
                      href="https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-install/SKILL.md"
                      target="_blank"
                      rel="noreferrer"
                      className="text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] underline underline-offset-4"
                    >
                      Zig Install Skill
                    </a>
                    <a
                      href="https://github.com/ctdoteam1110/Zig-anything/releases/tag/v0.1.0"
                      target="_blank"
                      rel="noreferrer"
                      className="text-[var(--bp-amber)] hover:text-[var(--bp-amber-hover)] underline underline-offset-4"
                    >
                      Release v0.1.0
                    </a>
                    <a
                      href="https://github.com/ctdoteam1110/Zig-anything"
                      target="_blank"
                      rel="noreferrer"
                      className="text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] underline underline-offset-4"
                    >
                      GitHub Repository
                    </a>
                  </div>
                </div>

                <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] font-mono text-xs tabular-nums">
                  <div className="grid grid-cols-2 border-b border-[var(--bp-line-mid)]">
                    <span className="px-3 py-2 border-r border-[var(--bp-line-mid)] text-[var(--bp-muted)]">DRAWING ID</span>
                    <span className="px-3 py-2 text-[var(--bp-chalk)] font-semibold">ZA-0.16.0</span>
                  </div>
                  <div className="grid grid-cols-2 border-b border-[var(--bp-line-mid)]">
                    <span className="px-3 py-2 border-r border-[var(--bp-line-mid)] text-[var(--bp-muted)]">VERIFICATION</span>
                    <span className="px-3 py-2 text-[var(--bp-cyan)]">14/14 GATE · 38/38 SELFTEST</span>
                  </div>
                  <div className="grid grid-cols-2">
                    <span className="px-3 py-2 border-r border-[var(--bp-line-mid)] text-[var(--bp-muted)]">NAVIGATION</span>
                    <a href="#top" className="px-3 py-2 text-[var(--bp-amber)] hover:text-[var(--bp-amber-hover)] no-underline">
                      Back to sheet top ^
                    </a>
                  </div>
                </div>
              </div>
            </footer>
          </div>

          {/* Right Coordinate Rail (Desktop) */}
          <div aria-hidden="true" className="hidden min-[900px]:flex flex-col justify-between py-6 bp-rail-right">
            {SHEET_ROW_ZONES.map((r) => (
              <span
                key={`sr-${r}`}
                className="flex-1 bp-row-tick flex items-center justify-center font-mono text-xs text-[var(--bp-chalk)] pl-[20%]"
              >
                {r}
              </span>
            ))}
          </div>
        </div>

        {/* Bottom Sheet Closure Coordinate Bar (Desktop) */}
        <div
          aria-hidden="true"
          className="hidden min-[900px]:grid grid-cols-6 items-end bg-[var(--bp-margin)] px-[2.18%] h-7"
          style={{
            boxShadow:
              'inset 0 1.5px 0 rgba(232,239,245,0.88), inset 0 5px 0 #071e38, inset 0 6.5px 0 rgba(232,239,245,0.62)',
          }}
        >
          {COL_ZONES.map((z) => (
            <span
              key={`fb-${z}`}
              className="bp-zone-tick h-[68%] flex items-center justify-center font-mono text-xs text-[var(--bp-chalk)] tracking-wider"
            >
              {z}
            </span>
          ))}
        </div>
      </main>
    </div>
  );
}
