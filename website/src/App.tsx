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
import {
  LOCALES,
  applyDocumentMeta,
  assetUrl,
  loadMessages,
  persistAndSyncLocaleUrl,
  type Locale,
  type Messages,
} from './i18n';

const COL_ZONES = ['A1', 'B1', 'C1', 'D1', 'E1', 'F1'];
const HERO_ROW_ZONES = ['1', '2', '3', '4'];
const SHEET_ROW_ZONES = ['5', '6', '7', '8', '9', '10', '11', '12'];

const PHASES: readonly Phase[] = ['plan', 'unit', 'verify', 'whole-app', 'tooling'];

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

interface AppProps {
  initialLocale: Locale;
  initialMessages: Messages;
}

export default function App({ initialLocale, initialMessages }: AppProps) {
  const isDesktop = useIsDesktop();
  const initialSearch = useMemo(() => readInitialSearch(), []);

  const [locale, setLocale] = useState<Locale>(initialLocale);
  const [messages, setMessages] = useState<Messages>(initialMessages);
  const localeReqRef = useRef(0);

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

  const gridTextureUrl = useMemo(() => assetUrl('assets/plates/blueprint-grid-texture.png'), []);
  const sealPlateUrl = useMemo(() => assetUrl('assets/plates/verified-seal.png'), []);
  const flowPlateUrl = useMemo(() => assetUrl('assets/plates/flow-schematic-plate.png'), []);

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
      const localizedDesc = messages.commandsSection.commands[entry.cmd] ?? entry.desc;
      return (
        entry.cmd.toLowerCase().includes(normalizedQuery) ||
        entry.desc.toLowerCase().includes(normalizedQuery) ||
        localizedDesc.toLowerCase().includes(normalizedQuery) ||
        entry.phase.toLowerCase().includes(normalizedQuery)
      );
    });
  }, [phaseFilter, normalizedQuery, messages]);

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

  async function switchLocale(next: Locale) {
    if (next === locale) return;
    const reqId = ++localeReqRef.current;
    const nextMessages = await loadMessages(next);
    if (reqId !== localeReqRef.current) return;
    if (next === 'vi' && typeof document !== 'undefined' && 'fonts' in document) {
      void document.fonts.load('400 16px "Be Vietnam Pro"');
    }
    setLocale(next);
    setMessages(nextMessages);
    applyDocumentMeta(next, nextMessages);
    persistAndSyncLocaleUrl(next);
  }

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
  const isCjk = locale === 'ja' || locale === 'ko' || locale === 'zh';

  const heroHeadlineFontSize =
    locale === 'en' ? '3.6337cqw' : locale === 'vi' ? '3.00cqw' : '2.85cqw';
  const heroBodyFontSize = locale === 'en' ? '1.34cqw' : '1.20cqw';
  const navFontSize = locale === 'en' ? '1.35cqw' : locale === 'vi' ? '1.08cqw' : '1.18cqw';
  const calloutFontSize = locale === 'en' ? '1.26cqw' : '1.12cqw';

  const activeInstallText = messages.demosSection.installTabs[activeInstall.id];
  const activeTranscriptText = messages.transcriptsSection.tabs[activeTranscript.id];
  const activeGateText = messages.gateSection.checks[activeGateCheck.name] ?? {
    enforces: activeGateCheck.enforces,
    caughtBySelftest: activeGateCheck.caughtBySelftest,
  };

  return (
    <div className="min-h-screen bg-[var(--bp-ground)] text-[var(--bp-chalk)]">
      <a href="#main-content" className="skip-link">
        {messages.skipToContent}
      </a>

      <main id="main-content" className="w-full max-w-[1600px] mx-auto">
        {isDesktop ? (
          <section
            id="top"
            aria-label={messages.heroAriaLabel}
            className="bp-grid-surface bp-hero-sheet"
            style={{ backgroundImage: `url('${gridTextureUrl}')` }}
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
              aria-label={messages.homeAriaLabel}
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
                fontSize: locale === 'en' ? '1.16cqw' : '1.02cqw',
                lineHeight: 1.05,
              }}
            >
              {messages.drawingId}
            </div>

            {/* Compact Blueprint Language Switcher in Header Bay */}
            <div
              role="group"
              aria-label={messages.languageSwitcherLabel}
              className="grid grid-cols-5 border border-[var(--bp-line-mid)] bg-[var(--bp-deep)]"
              style={{
                position: 'absolute',
                left: '36.4%',
                top: '6.95%',
                width: '14.3%',
                height: '4.1%',
              }}
            >
              {LOCALES.map((item) => {
                const active = item.code === locale;
                return (
                  <button
                    key={item.code}
                    type="button"
                    aria-pressed={active}
                    aria-label={item.nativeName}
                    title={item.nativeName}
                    onClick={() => void switchLocale(item.code)}
                    className={`font-mono border-r last:border-r-0 border-[var(--bp-line-soft)] cursor-pointer transition-colors ${
                      active
                        ? 'bg-[var(--bp-amber)] text-[var(--bp-amber-ink)] font-semibold'
                        : 'bg-[var(--bp-deep)] text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] hover:bg-[var(--bp-panel)]'
                    }`}
                    style={{ fontSize: '0.86cqw', lineHeight: 1 }}
                  >
                    {item.shortLabel}
                  </button>
                );
              })}
            </div>

            <nav
              aria-label={messages.navPrimaryAria}
              className="flex items-center justify-between font-mono text-[var(--bp-chalk)] whitespace-nowrap"
              style={{
                position: 'absolute',
                left: 'var(--r-nav-links-x)',
                top: 'var(--r-nav-links-y)',
                width: 'var(--r-nav-links-w)',
                height: 'var(--r-nav-links-h)',
                fontSize: navFontSize,
              }}
            >
              <a
                href="#demos"
                className="py-1 text-[var(--bp-chalk)] no-underline border-b-[1.5px] border-[var(--bp-chalk)] hover:text-[var(--bp-amber)] hover:border-[var(--bp-amber)] transition-colors"
              >
                {messages.navProof}
              </a>
              <a
                href="#gate"
                className="py-1 text-[var(--bp-chalk-dim)] no-underline hover:text-[var(--bp-amber)] transition-colors"
              >
                {messages.navGate}
              </a>
              <a
                href="#languages"
                className="py-1 text-[var(--bp-chalk-dim)] no-underline hover:text-[var(--bp-amber)] transition-colors"
              >
                {messages.navLanguages}
              </a>
              <a
                href="#commands"
                className="py-1 text-[var(--bp-chalk-dim)] no-underline hover:text-[var(--bp-amber)] transition-colors"
              >
                {messages.navCommands}
              </a>
              <a
                href="https://github.com/ctdoteam1110/Zig-anything"
                target="_blank"
                rel="noreferrer"
                className="py-1 text-[var(--bp-chalk-dim)] no-underline hover:text-[var(--bp-amber)] transition-colors"
              >
                {messages.navGitHub}
              </a>
            </nav>

            {/* Seal Plate */}
            <img
              src={sealPlateUrl}
              alt={messages.verifiedSealAlt}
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
              src={flowPlateUrl}
              alt={messages.flowSchematicAlt}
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
                fontSize: locale === 'en' ? '1.42cqw' : '1.18cqw',
                lineHeight: 1.05,
              }}
            >
              {messages.hero.stageOriginal}
            </div>

            <div
              className="flex flex-col items-center justify-center font-mono text-[var(--bp-chalk)] text-center whitespace-nowrap"
              style={{
                position: 'absolute',
                left: 'var(--r-node-record-x)',
                top: 'var(--r-node-record-y)',
                width: 'var(--r-node-record-w)',
                height: 'var(--r-node-record-h)',
                fontSize: locale === 'en' ? '1.36cqw' : '1.14cqw',
                lineHeight: 1.24,
              }}
            >
              <span>{messages.hero.stageRecordLine1}</span>
              <span>{messages.hero.stageRecordLine2}</span>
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
              {messages.hero.stagePort}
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
                fontSize: locale === 'en' ? '1.40cqw' : '1.22cqw',
                lineHeight: 1.22,
              }}
            >
              <span className="bp-hit-primary">{messages.hero.stageGateLine1}</span>
              <span className="text-[var(--bp-cyan)] font-medium bp-hit-metric">{messages.hero.stageGateLine2}</span>
            </a>

            <div
              className="flex flex-col items-center justify-center font-mono text-[var(--bp-chalk)] text-center whitespace-nowrap"
              style={{
                position: 'absolute',
                left: 'var(--r-node-switch-x)',
                top: 'var(--r-node-switch-y)',
                width: 'var(--r-node-switch-w)',
                height: 'var(--r-node-switch-h)',
                fontSize: locale === 'en' ? '1.36cqw' : '1.12cqw',
                lineHeight: 1.24,
                paddingRight: '0.8cqw',
              }}
            >
              <span>{messages.hero.stageSwitchLine1}</span>
              <span>{messages.hero.stageSwitchLine2}</span>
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
                fontSize: calloutFontSize,
                lineHeight: 1.3,
                paddingLeft: '1.05cqw',
                paddingTop: '0.35cqw',
              }}
            >
              <span className="text-[var(--bp-chalk)] bp-hit-primary">demo/fuzzy-zig</span>
              <span className="text-[var(--bp-cyan)] bp-hit-metric">{messages.hero.calloutFuzzyMetric}</span>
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
                fontSize: calloutFontSize,
                lineHeight: 1.3,
                paddingLeft: '1.05cqw',
                paddingTop: '0.35cqw',
              }}
            >
              <span className="text-[var(--bp-chalk)] bp-hit-primary">demo/colorsys-zig</span>
              <span className="text-[var(--bp-cyan)] bp-hit-metric">{messages.hero.calloutColorsysMetric}</span>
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
                fontSize: calloutFontSize,
                lineHeight: 1.3,
                paddingLeft: '1.05cqw',
                paddingTop: '0.35cqw',
              }}
            >
              <span className="text-[var(--bp-chalk)] bp-hit-primary">demo/c-math-zig</span>
              <span className="text-[var(--bp-cyan)] bp-hit-metric">{messages.hero.calloutCmathMetric}</span>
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
                fontSize: calloutFontSize,
                lineHeight: 1.3,
                paddingLeft: '1.05cqw',
                paddingTop: '0.35cqw',
              }}
            >
              <span className="text-[var(--bp-chalk)] bp-hit-primary">selftest</span>
              <span className="text-[var(--bp-cyan)] bp-hit-metric">{messages.hero.calloutSelftestMetric}</span>
            </button>

            {/* Lower Left Display Headline + Proof Copy */}
            <h1
              className="font-display font-bold uppercase text-[var(--bp-chalk)] m-0 tracking-[0.012em]"
              style={{
                position: 'absolute',
                left: 'var(--r-hero-headline-x)',
                top: 'var(--r-hero-headline-y)',
                width: locale === 'en' ? 'var(--r-hero-headline-w)' : '47%',
                height: 'var(--r-hero-headline-h)',
                fontSize: heroHeadlineFontSize,
                lineHeight: isCjk ? 1.12 : 1.04,
              }}
            >
              {messages.hero.headlineLine1}
              <br />
              {messages.hero.headlineLine2}
            </h1>

            <p
              className={`${locale === 'en' ? 'font-mono' : 'font-prose'} text-[var(--bp-chalk-dim)] m-0`}
              style={{
                position: 'absolute',
                left: 'var(--r-hero-body-x)',
                top: 'var(--r-hero-body-y)',
                width: 'var(--r-hero-body-w)',
                height: 'var(--r-hero-body-h)',
                fontSize: heroBodyFontSize,
                lineHeight: 1.46,
              }}
            >
              {messages.hero.body}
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
                fontSize: locale === 'en' ? '1.30cqw' : '1.14cqw',
                lineHeight: 1.05,
                paddingLeft: '0.58cqw',
                paddingBottom: '0.07cqw',
              }}
            >
              <span className="inline-flex items-center gap-[0.55cqw] border-b-[1.5px] border-current pb-[0.16cqw]">
                <span>{messages.hero.skillGuide}</span>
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
                fontSize: locale === 'en' ? '1.24cqw' : '1.08cqw',
              }}
            >
              {messages.hero.titleBlockLabel}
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
              {messages.hero.dwgCode}
            </div>

            <div
              role="tablist"
              aria-label={messages.hero.installTabsAria}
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
                const tabText = messages.demosSection.installTabs[tab.id];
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
                    className={`font-mono cursor-pointer transition-colors border-r last:border-r-0 border-[var(--bp-line-mid)] whitespace-nowrap px-1 truncate ${
                      active
                        ? 'bg-[var(--bp-amber)] text-[var(--bp-amber-ink)] font-semibold'
                        : 'bg-[var(--bp-panel)] text-[var(--bp-chalk)] hover:bg-[var(--bp-ground)]'
                    }`}
                    style={{ fontSize: locale === 'en' ? '1.08cqw' : '0.94cqw' }}
                  >
                    {tabText.label}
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
                aria-label={`${messages.hero.copy} ${activeInstallText.label} ${messages.hero.copySnippetSuffix}`}
                className="shrink-0 h-[72%] px-[0.95cqw] rounded-[4px] border-[1.5px] border-[#B6CBE0] bg-[#09273D] font-mono font-normal text-[var(--bp-chalk)] hover:border-[var(--bp-amber)] hover:text-[var(--bp-amber)] cursor-pointer transition-colors"
                style={{ fontSize: locale === 'en' ? '1.38cqw' : '1.16cqw' }}
              >
                {copiedKey === 'install'
                  ? messages.hero.copied
                  : copiedKey === 'error'
                  ? messages.hero.copyFailed
                  : messages.hero.copy}
              </button>
              <span className="sr-only" aria-live="polite">
                {copiedKey === 'install' ? messages.hero.copiedAnnouncement : ''}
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
                fontFamily:
                  locale === 'en'
                    ? '"Iosevka Charon Mono", monospace'
                    : '"Blueprint Mono", "Iosevka Charon Mono", monospace',
                fontSize: locale === 'en' ? '1.44cqw' : '1.28cqw',
              }}
            >
              {messages.hero.downloadRelease}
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
                fontSize: locale === 'en' ? '1.52cqw' : '1.24cqw',
                lineHeight: 1.05,
              }}
            >
              {messages.hero.foldDemosTitle}
            </h2>

            <a
              href="#demos"
              aria-label={messages.hero.foldJumpAria}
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
                  fontSize: locale === 'en' ? '1.16cqw' : '1.05cqw',
                }}
              >
                <span className="flex items-center px-[0.75cqw] border-r border-[var(--bp-line)]">
                  {messages.hero.foldColTarget}
                </span>
                <span className="flex items-center px-[0.75cqw] border-r border-[var(--bp-line)]">
                  {messages.hero.foldColSource}
                </span>
                <span className="flex items-center px-[0.75cqw] border-r border-[var(--bp-line)]">
                  {messages.hero.foldColCases}
                </span>
                <span className="flex items-center px-[0.75cqw]">{messages.hero.foldColGate}</span>
              </div>
            </a>
          </section>
        ) : (
          <section
            id="top"
            aria-label={messages.heroAriaLabel}
            className="bp-grid-surface border-[1.5px] border-[var(--bp-line)]"
            style={{ backgroundImage: `url('${gridTextureUrl}')` }}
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
                    src={sealPlateUrl}
                    alt={messages.verifiedSealAlt}
                    className="w-10 h-10 object-cover shrink-0"
                  />
                </div>
              </div>

              {/* Mobile Language Selector Bar */}
              <div
                role="group"
                aria-label={messages.languageSwitcherLabel}
                className="grid grid-cols-5 border border-[var(--bp-line-mid)] bg-[var(--bp-deep)] mt-2.5"
              >
                {LOCALES.map((item) => {
                  const active = item.code === locale;
                  return (
                    <button
                      key={`mob-${item.code}`}
                      type="button"
                      aria-pressed={active}
                      aria-label={item.nativeName}
                      onClick={() => void switchLocale(item.code)}
                      className={`min-h-[34px] font-mono text-xs border-r last:border-r-0 border-[var(--bp-line-soft)] cursor-pointer transition-colors ${
                        active
                          ? 'bg-[var(--bp-amber)] text-[var(--bp-amber-ink)] font-semibold'
                          : 'bg-[var(--bp-deep)] text-[var(--bp-chalk-dim)]'
                      }`}
                    >
                      {item.shortLabel}
                    </button>
                  );
                })}
              </div>

              <nav
                aria-label={messages.navPrimaryAria}
                className="flex flex-wrap items-center gap-x-4 gap-y-1 mt-2 pt-2 border-t border-[var(--bp-line-soft)] font-mono text-xs"
              >
                <a href="#demos" className="py-1.5 text-[var(--bp-chalk)] border-b border-[var(--bp-chalk)] no-underline">
                  {messages.navProof}
                </a>
                <a href="#gate" className="py-1.5 text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] no-underline">
                  {messages.navGate}
                </a>
                <a
                  href="#languages"
                  className="py-1.5 text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] no-underline"
                >
                  {messages.navLanguages}
                </a>
                <a
                  href="#commands"
                  className="py-1.5 text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] no-underline"
                >
                  {messages.navCommands}
                </a>
                <a
                  href="https://github.com/ctdoteam1110/Zig-anything"
                  target="_blank"
                  rel="noreferrer"
                  className="py-1.5 text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] no-underline"
                >
                  {messages.navGitHub}
                </a>
              </nav>
            </header>

            <div className="px-4 py-5 space-y-4">
              <h1
                className={`font-display font-bold uppercase text-[var(--bp-chalk)] tracking-[0.012em] m-0 ${
                  isCjk ? 'text-[2.0rem] leading-[1.12]' : locale === 'vi' ? 'text-[2.1rem] leading-[1.06]' : 'text-[2.25rem] leading-[1.02]'
                }`}
              >
                {messages.hero.headlineLine1}
                <br />
                {messages.hero.headlineLine2}
              </h1>

              <p className="font-prose text-[15px] leading-[1.5] text-[var(--bp-chalk-dim)] max-w-[65ch] m-0">
                {messages.hero.body}
              </p>

              <a
                href="https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/SKILL.md"
                target="_blank"
                rel="noreferrer"
                className="inline-flex items-center gap-2 font-mono text-sm font-medium text-[var(--bp-chalk)] hover:text-[var(--bp-amber)] border-b-[1.5px] border-current pb-0.5 no-underline"
              >
                <span>{messages.hero.skillGuide}</span>
                <ArrowRightSvg className="w-4 h-3 shrink-0" />
              </a>

              {/* Mobile Architectural Title Block */}
              <div className="bg-[var(--bp-panel)] border-[1.5px] border-[var(--bp-line)]">
                <div className="flex items-center justify-between border-b-[1.5px] border-[var(--bp-line)] px-3 py-2 font-mono text-xs text-[var(--bp-chalk)] gap-2">
                  <span className="truncate">{messages.hero.titleBlockLabel}</span>
                  <span className="font-semibold text-[var(--bp-chalk-dim)] shrink-0">{messages.hero.dwgCode}</span>
                </div>

                <div
                  role="tablist"
                  aria-label={messages.hero.installTabsAria}
                  className="grid grid-cols-2 border-b border-[var(--bp-line)]"
                >
                  {INSTALL_TABS.map((tab, idx) => {
                    const active = tab.id === installId;
                    const tabText = messages.demosSection.installTabs[tab.id];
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
                        {tabText.label}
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
                      aria-label={`${messages.hero.copy} ${activeInstallText.label} ${messages.hero.copySnippetSuffix}`}
                      className="shrink-0 min-h-[36px] px-3 rounded-[4px] border-[1.5px] border-[#B6CBE0] bg-[#09273D] font-mono text-xs text-[var(--bp-chalk)] cursor-pointer"
                    >
                      {copiedKey === 'install'
                        ? messages.hero.copied
                        : copiedKey === 'error'
                        ? messages.hero.copyFailed
                        : messages.hero.copy}
                    </button>
                  </div>

                  <a
                    href="https://github.com/ctdoteam1110/Zig-anything/releases/tag/v0.1.0"
                    target="_blank"
                    rel="noreferrer"
                    className="flex items-center justify-center min-h-[46px] rounded-[9px] bg-[var(--bp-amber)] hover:bg-[var(--bp-amber-hover)] text-[#0E1721] font-mono text-sm font-medium no-underline transition-colors"
                  >
                    {messages.hero.downloadRelease}
                  </a>
                </div>
              </div>

              {/* Mobile 5-Stage Diazo Flow Diagram + Interactive Proof Callouts */}
              <div className="border-[1.5px] border-[var(--bp-line-mid)] bg-[var(--bp-deep)] p-3 space-y-3">
                <div className="space-y-1.5 font-mono text-xs" aria-label={messages.hero.flowAriaLabel}>
                  <div className="flex items-center justify-between px-2.5 py-2 border border-[var(--bp-line)] bg-[var(--bp-panel)] bp-corner-ticks">
                    <span className="text-[var(--bp-muted)] tabular-nums">01</span>
                    <span className="text-[var(--bp-chalk)] font-medium">{messages.hero.stageOriginal}</span>
                  </div>
                  <div className="flex justify-center" aria-hidden="true">
                    <svg viewBox="0 0 12 12" className="w-3 h-3 text-[var(--bp-line)]" fill="none">
                      <path
                        d="M6 1V10M2 6.5L6 10.5L10 6.5"
                        stroke="currentColor"
                        strokeWidth="1.4"
                        strokeLinecap="square"
                      />
                    </svg>
                  </div>
                  <div className="flex items-center justify-between px-2.5 py-2 border border-[var(--bp-line)] bg-[var(--bp-panel)] bp-corner-ticks">
                    <span className="text-[var(--bp-muted)] tabular-nums">02</span>
                    <span className="text-[var(--bp-chalk)] font-medium">
                      {messages.hero.stageRecordLine1} · {messages.hero.stageRecordLine2}
                    </span>
                  </div>
                  <div className="flex justify-center" aria-hidden="true">
                    <svg viewBox="0 0 12 12" className="w-3 h-3 text-[var(--bp-line)]" fill="none">
                      <path
                        d="M6 1V10M2 6.5L6 10.5L10 6.5"
                        stroke="currentColor"
                        strokeWidth="1.4"
                        strokeLinecap="square"
                      />
                    </svg>
                  </div>
                  <div className="flex items-center justify-between px-2.5 py-2 border border-[var(--bp-line)] bg-[var(--bp-panel)] bp-corner-ticks">
                    <span className="text-[var(--bp-muted)] tabular-nums">03</span>
                    <span className="text-[var(--bp-chalk)] font-medium">{messages.hero.stagePort}</span>
                  </div>
                  <div className="flex justify-center" aria-hidden="true">
                    <svg viewBox="0 0 12 12" className="w-3 h-3 text-[var(--bp-line)]" fill="none">
                      <path
                        d="M6 1V10M2 6.5L6 10.5L10 6.5"
                        stroke="currentColor"
                        strokeWidth="1.4"
                        strokeLinecap="square"
                      />
                    </svg>
                  </div>
                  <a
                    href="#gate"
                    className="flex items-center justify-between px-2.5 py-2 border border-[var(--bp-cyan)] bg-[var(--bp-panel)] bp-corner-ticks no-underline"
                  >
                    <span className="text-[var(--bp-muted)] tabular-nums">04</span>
                    <span className="text-[var(--bp-chalk)] font-medium">
                      {messages.hero.stageGateLine1}{' '}
                      <span className="text-[var(--bp-cyan)] font-semibold">{messages.hero.stageGateLine2}</span>
                    </span>
                  </a>
                  <div className="flex justify-center" aria-hidden="true">
                    <svg viewBox="0 0 12 12" className="w-3 h-3 text-[var(--bp-line)]" fill="none">
                      <path
                        d="M6 1V10M2 6.5L6 10.5L10 6.5"
                        stroke="currentColor"
                        strokeWidth="1.4"
                        strokeLinecap="square"
                      />
                    </svg>
                  </div>
                  <div className="flex items-center justify-between px-2.5 py-2 border border-[var(--bp-line)] bg-[var(--bp-panel)] bp-corner-ticks">
                    <span className="text-[var(--bp-muted)] tabular-nums">05</span>
                    <span className="text-[var(--bp-chalk)] font-medium">
                      {messages.hero.stageSwitchLine1} {messages.hero.stageSwitchLine2}
                    </span>
                  </div>
                </div>

                <div className="grid grid-cols-2 gap-2 font-mono text-xs tabular-nums pt-1 border-t border-[var(--bp-line-soft)]">
                  <button
                    type="button"
                    onClick={() => jumpToDemo('demo/fuzzy-zig')}
                    className="text-left p-2 border border-[var(--bp-line-soft)] bg-[var(--bp-panel)] text-[var(--bp-chalk)] cursor-pointer"
                  >
                    <span className="block truncate">demo/fuzzy-zig</span>
                    <span className="block text-[var(--bp-cyan)]">{messages.hero.calloutFuzzyMetric}</span>
                  </button>
                  <button
                    type="button"
                    onClick={() => jumpToDemo('demo/colorsys-zig')}
                    className="text-left p-2 border border-[var(--bp-line-soft)] bg-[var(--bp-panel)] text-[var(--bp-chalk)] cursor-pointer"
                  >
                    <span className="block truncate">demo/colorsys-zig</span>
                    <span className="block text-[var(--bp-cyan)]">{messages.hero.calloutColorsysMetric}</span>
                  </button>
                  <button
                    type="button"
                    onClick={() => jumpToDemo('demo/c-math-zig')}
                    className="text-left p-2 border border-[var(--bp-line-soft)] bg-[var(--bp-panel)] text-[var(--bp-chalk)] cursor-pointer"
                  >
                    <span className="block truncate">demo/c-math-zig</span>
                    <span className="block text-[var(--bp-cyan)]">{messages.hero.calloutCmathMetric}</span>
                  </button>
                  <button
                    type="button"
                    onClick={() => jumpToTranscript('selftest')}
                    className="text-left p-2 border border-[var(--bp-line-soft)] bg-[var(--bp-panel)] text-[var(--bp-chalk)] cursor-pointer"
                  >
                    <span className="block truncate">selftest</span>
                    <span className="block text-[var(--bp-cyan)]">{messages.hero.calloutSelftestMetric}</span>
                  </button>
                </div>
              </div>
            </div>
          </section>
        )}

        {/* Below-the-Fold Unified Diazo Blueprint Sheet Body */}
        <div
          className="bp-grid-surface bp-sheet-frame"
          style={{ backgroundImage: `url('${gridTextureUrl}')` }}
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
                    {messages.demosSection.mobileTitle}
                  </h2>
                  <span className="font-mono text-xs text-[var(--bp-cyan)] tabular-nums">
                    {messages.demosSection.sectionMeta}
                  </span>
                </div>
              ) : null}

              <div className={isDesktop ? 'px-6 pb-6 pt-3 space-y-6' : 'p-4 sm:p-6 space-y-6'}>
                {/* Desktop Verified Schedule Table */}
                <div className="hidden md:block border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] overflow-x-auto">
                  <table className="w-full border-collapse text-left font-mono text-xs sm:text-sm tabular-nums">
                    <thead>
                      <tr className="bg-[var(--bp-header)] border-b-[1.5px] border-[var(--bp-line)] text-[var(--bp-chalk)]">
                        <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">
                          {messages.demosSection.tableHeaders.target}
                        </th>
                        <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">
                          {messages.demosSection.tableHeaders.source}
                        </th>
                        <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">
                          {messages.demosSection.tableHeaders.bridge}
                        </th>
                        <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">
                          {messages.demosSection.tableHeaders.recorded}
                        </th>
                        <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">
                          {messages.demosSection.tableHeaders.heldOut}
                        </th>
                        <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">
                          {messages.demosSection.tableHeaders.gate}
                        </th>
                        <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">
                          {messages.demosSection.tableHeaders.singleCallNote}
                        </th>
                        <th className="px-3.5 py-3 font-semibold">{messages.demosSection.tableHeaders.artifacts}</th>
                      </tr>
                    </thead>
                    <tbody>
                      {VERIFIED_DEMOS.map((demo) => {
                        const isHi = highlightedDemo === demo.repoPath;
                        const locDemo = messages.demosSection.demos[demo.repoPath] ?? demo;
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
                              {locDemo.recorded}
                            </td>
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-cyan)]">
                              {locDemo.heldOut}
                            </td>
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-ok)] font-semibold">
                              {demo.gate}
                            </td>
                            <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-muted)]">
                              {locDemo.singleCallNote}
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
                          {messages.demosSection.selftestSource}
                        </td>
                        <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-chalk-dim)]">
                          {messages.demosSection.selftestBridge}
                        </td>
                        <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-cyan)]">
                          {messages.demosSection.selftestRecorded}
                        </td>
                        <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-cyan)]">
                          {messages.demosSection.selftestHeldOut}
                        </td>
                        <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-ok)] font-semibold">
                          14/14 PASS
                        </td>
                        <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-muted)]">
                          {messages.demosSection.selftestNote}
                        </td>
                        <td className="px-3.5 py-3 whitespace-nowrap">
                          <button
                            type="button"
                            onClick={() => jumpToTranscript('selftest')}
                            className="font-mono text-xs text-[var(--bp-amber)] hover:text-[var(--bp-amber-hover)] underline underline-offset-4 bg-transparent border-0 p-0 cursor-pointer"
                          >
                            {messages.demosSection.viewTranscript} -&gt;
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
                    const locDemo = messages.demosSection.demos[demo.repoPath] ?? demo;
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
                          <span>
                            {messages.demosSection.mobileRecordedLabel} {locDemo.recorded}
                          </span>
                          <span>
                            {messages.demosSection.mobileHeldOutLabel} {locDemo.heldOut}
                          </span>
                        </div>
                        <div className="text-[var(--bp-muted)]">{locDemo.singleCallNote}</div>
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
                    <div className="text-[var(--bp-chalk-dim)]">{messages.demosSection.selftestSource}</div>
                    <div className="text-[var(--bp-cyan)]">
                      {messages.demosSection.selftestRecorded} · {messages.demosSection.selftestHeldOut}
                    </div>
                    <button
                      type="button"
                      onClick={() => jumpToTranscript('selftest')}
                      className="min-h-[36px] text-[var(--bp-amber)] underline underline-offset-4 bg-transparent border-0 p-0 cursor-pointer"
                    >
                      {messages.demosSection.viewTranscript} -&gt;
                    </button>
                  </article>
                </div>

                {/* Honest Batch-Overhead Note */}
                <div className="border-[1.5px] border-[var(--bp-line-mid)] bg-[var(--bp-deep)] px-4 py-3.5 flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                  <p className="font-prose text-sm sm:text-base text-[var(--bp-chalk-dim)] max-w-[70ch] m-0">
                    {messages.demosSection.batchNoteBefore}
                    <span className="font-mono text-[var(--bp-chalk)] tabular-nums">0.02x–0.36x</span>
                    {messages.demosSection.batchNoteMiddle}
                    <code className="font-mono text-[var(--bp-cyan)]">zig-anything profile --batch</code>
                    {messages.demosSection.batchNoteAfter}
                  </p>
                  {highlightedDemo ? (
                    <button
                      type="button"
                      onClick={() => setHighlightedDemo(null)}
                      className="shrink-0 min-h-[36px] px-3 border border-[var(--bp-line-mid)] bg-[var(--bp-panel)] font-mono text-xs text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] cursor-pointer"
                    >
                      {messages.demosSection.clearHighlight}
                    </button>
                  ) : null}
                </div>

                {/* Full Quickstart Command Block */}
                <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)]">
                  <div className="flex flex-wrap items-center justify-between gap-3 px-4 py-2.5 border-b-[1.5px] border-[var(--bp-line)] bg-[var(--bp-header)]">
                    <span className="font-mono text-xs sm:text-sm font-medium text-[var(--bp-chalk)]">
                      {messages.demosSection.completeSheetPrefix} {activeInstallText.label.toUpperCase()}
                    </span>
                    <div
                      role="tablist"
                      aria-label={messages.demosSection.fullTabsAria}
                      className="flex flex-wrap gap-1.5"
                    >
                      {INSTALL_TABS.map((tab, idx) => {
                        const active = tab.id === installId;
                        const tabText = messages.demosSection.installTabs[tab.id];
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
                            {tabText.label}
                          </button>
                        );
                      })}
                    </div>
                  </div>

                  <div className="p-4 space-y-3">
                    <div className="flex flex-wrap items-center justify-between gap-3">
                      <p className="font-prose text-sm sm:text-base text-[var(--bp-chalk-dim)] max-w-[70ch] m-0">
                        {activeInstallText.note}
                      </p>
                      <button
                        type="button"
                        onClick={() => copyText('full-install', activeInstall.code)}
                        className="min-h-[40px] px-4 rounded-[4px] border-[1.5px] border-[#B6CBE0] bg-[#09273D] font-mono text-xs text-[var(--bp-chalk)] hover:border-[var(--bp-amber)] hover:text-[var(--bp-amber)] cursor-pointer bp-ease"
                      >
                        {copiedKey === 'full-install' ? messages.hero.copied : messages.demosSection.copyFullSnippet}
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
                  {messages.transcriptsSection.title}
                </h2>
                <span className="font-mono text-xs text-[var(--bp-chalk-dim)]">{messages.transcriptsSection.meta}</span>
              </div>

              <div className="p-4 sm:p-6">
                <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)]">
                  <div
                    role="tablist"
                    aria-label={messages.transcriptsSection.tabsAria}
                    className="grid grid-cols-1 sm:grid-cols-3 border-b-[1.5px] border-[var(--bp-line)]"
                  >
                    {BENCH_TRANSCRIPTS.map((tab, idx) => {
                      const active = tab.id === transcriptId;
                      const locTab = messages.transcriptsSection.tabs[tab.id];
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
                          <span>{locTab.label}</span>
                          <span
                            className={`text-[11px] truncate ${
                              active ? 'text-[var(--bp-amber-ink)]' : 'text-[var(--bp-muted)]'
                            }`}
                          >
                            {messages.transcriptsSection.badges[tab.id]}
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
                        {activeTranscriptText.summary}
                      </p>
                      <button
                        type="button"
                        onClick={() => copyText('transcript-cmd', activeTranscript.cmd)}
                        className="min-h-[38px] px-3.5 rounded-[4px] border-[1.5px] border-[#B6CBE0] bg-[#09273D] font-mono text-xs text-[var(--bp-chalk)] hover:border-[var(--bp-amber)] hover:text-[var(--bp-amber)] cursor-pointer bp-ease"
                      >
                        {copiedKey === 'transcript-cmd'
                          ? messages.transcriptsSection.copiedCommand
                          : messages.transcriptsSection.copyCommand}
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
                            {line.tag ? <span className={`font-semibold mr-2 ${tagColor}`}>[{line.tag}]</span> : null}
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
                  {messages.gateSection.title}
                </h2>
                <span className="font-mono text-xs text-[var(--bp-cyan)] tabular-nums">
                  {messages.gateSection.activeCheckPrefix} {String(activeGateCheck.index).padStart(2, '0')} / 14 (
                  {activeGateCheck.name})
                </span>
              </div>

              <div className="p-4 sm:p-6 space-y-5">
                <p className="font-prose text-sm sm:text-base text-[var(--bp-chalk-dim)] max-w-[70ch] m-0">
                  {messages.gateSection.leadBefore}
                  <code className="font-mono text-[var(--bp-cyan)]">src/port.zig</code>
                  {messages.gateSection.leadAfter}
                </p>

                <div className="grid grid-cols-1 lg:grid-cols-[1.15fr_0.85fr] gap-5 items-start">
                  {/* Left: 14 Grouped Gate Check Selectors */}
                  <div className="space-y-4">
                    {GATE_GROUPS.map((group) => {
                      const items = GATE_CHECKS.filter((c) => c.group === group);
                      const groupLabel = messages.gateSection.groups[group];
                      return (
                        <div key={group} className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)]">
                          <div className="px-3.5 py-2 border-b border-[var(--bp-line)] bg-[var(--bp-header)] flex items-center justify-between font-mono text-xs text-[var(--bp-chalk-dim)]">
                            <span className="font-semibold text-[var(--bp-chalk)]">{groupLabel.toUpperCase()}</span>
                            <span className="tabular-nums">
                              {items.length} {messages.gateSection.checksUnit}
                            </span>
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
                                  <span
                                    className={`tabular-nums shrink-0 ${
                                      selected ? 'text-[var(--bp-amber-ink)]' : 'text-[var(--bp-cyan)]'
                                    }`}
                                  >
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
                        {messages.gateSection.checkPrefix} {String(activeGateCheck.index).padStart(2, '0')} //{' '}
                        {activeGateCheck.name}
                      </span>
                      <span className="font-mono text-xs px-2 py-0.5 border border-[var(--bp-cyan)] text-[var(--bp-cyan)]">
                        {messages.gateSection.groups[activeGateCheck.group]}
                      </span>
                    </div>

                    <div className="p-4 space-y-4">
                      <div>
                        <div className="font-mono text-xs text-[var(--bp-muted)] uppercase mb-1">
                          {messages.gateSection.enforcesLabel}
                        </div>
                        <p className="font-prose text-sm sm:text-base text-[var(--bp-chalk)] m-0 leading-relaxed">
                          {renderInlineCode(activeGateText.enforces)}
                        </p>
                      </div>

                      <div>
                        <div className="font-mono text-xs text-[var(--bp-muted)] uppercase mb-1">
                          {messages.gateSection.failureLabel}
                        </div>
                        <pre className="m-0 p-3 bg-[var(--bp-deep)] border border-[var(--bp-line-soft)] font-mono text-xs text-[var(--bp-fail)] overflow-x-auto whitespace-pre-wrap break-words">
                          <code>{activeGateCheck.failureExample}</code>
                        </pre>
                      </div>

                      <div>
                        <div className="font-mono text-xs text-[var(--bp-muted)] uppercase mb-1">
                          {messages.gateSection.selftestProofLabel}
                        </div>
                        <p className="font-prose text-sm text-[var(--bp-chalk-dim)] m-0 leading-relaxed">
                          {renderInlineCode(activeGateText.caughtBySelftest)}
                        </p>
                      </div>

                      <div className="pt-2 border-t border-[var(--bp-line-soft)] flex items-center justify-between gap-3 font-mono text-xs">
                        <button
                          type="button"
                          onClick={() => setActiveGateIndex((i) => (i - 1 + GATE_CHECKS.length) % GATE_CHECKS.length)}
                          className="min-h-[40px] px-3.5 border border-[var(--bp-line-mid)] bg-[var(--bp-deep)] text-[var(--bp-chalk)] hover:border-[var(--bp-amber)] hover:text-[var(--bp-amber)] cursor-pointer bp-ease"
                        >
                          &lt;- {messages.gateSection.prevCheck}
                        </button>
                        <span className="text-[var(--bp-muted)] tabular-nums">
                          {String(activeGateCheck.index).padStart(2, '0')} {messages.gateSection.ofTotal}
                        </span>
                        <button
                          type="button"
                          onClick={() => setActiveGateIndex((i) => (i + 1) % GATE_CHECKS.length)}
                          className="min-h-[40px] px-3.5 border border-[var(--bp-line-mid)] bg-[var(--bp-deep)] text-[var(--bp-chalk)] hover:border-[var(--bp-amber)] hover:text-[var(--bp-amber)] cursor-pointer bp-ease"
                        >
                          {messages.gateSection.nextCheck} -&gt;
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
                  {messages.languagesSection.title}
                </h2>
                <span className="font-mono text-xs text-[var(--bp-cyan)] tabular-nums">
                  {verifiedCount} {messages.languagesSection.metaVerified} · {scaffoldedCount}{' '}
                  {messages.languagesSection.metaScaffolded} · {messages.languagesSection.metaTotalLanguages}
                </span>
              </div>

              <div className="p-4 sm:p-6 space-y-6">
                {/* 6-Station Calibration Strip */}
                <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)]">
                  <div className="px-4 py-2.5 border-b-[1.5px] border-[var(--bp-line)] bg-[var(--bp-header)] font-mono text-xs font-semibold text-[var(--bp-chalk)]">
                    {messages.languagesSection.pipelineHeading}
                  </div>
                  <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-6">
                    {PIPELINE_STEPS.map((step) => {
                      const locStep = messages.languagesSection.pipeline[step.num] ?? step;
                      return (
                        <div
                          key={step.num}
                          className="p-3.5 border-b lg:border-b-0 sm:border-r last:border-b-0 last:border-r-0 border-[var(--bp-line-mid)] flex flex-col gap-2"
                        >
                          <div className="flex items-center justify-between gap-2 font-mono text-xs tabular-nums">
                            <span className="font-semibold text-[var(--bp-amber)]">{step.num}</span>
                            <span className="text-[var(--bp-cyan)]">{locStep.role}</span>
                          </div>
                          <div className="font-mono text-sm font-semibold text-[var(--bp-chalk)]">{step.cmd}</div>
                          <p className="font-prose text-xs sm:text-[13px] text-[var(--bp-chalk-dim)] m-0 leading-snug">
                            {locStep.detail}
                          </p>
                        </div>
                      );
                    })}
                  </div>
                </div>

                {/* Language Support Controls + Schedule */}
                <div className="space-y-3">
                  <div className="flex flex-wrap items-center justify-between gap-3">
                    <div
                      className="flex flex-wrap gap-2"
                      role="group"
                      aria-label={messages.languagesSection.filterAria}
                    >
                      {(
                        [
                          { id: 'all', label: `${messages.languagesSection.filterAll} (${LANGUAGES.length})` },
                          { id: 'Verified', label: `${messages.languagesSection.filterVerified} (${verifiedCount})` },
                          {
                            id: 'Scaffolded',
                            label: `${messages.languagesSection.filterScaffolded} (${scaffoldedCount})`,
                          },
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
                      {messages.languagesSection.statusDocLink} -&gt;
                    </a>
                  </div>

                  {/* Desktop Language Matrix */}
                  <div className="hidden md:block border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] overflow-x-auto">
                    <table className="w-full border-collapse text-left font-mono text-xs sm:text-sm">
                      <thead>
                        <tr className="bg-[var(--bp-header)] border-b-[1.5px] border-[var(--bp-line)] text-[var(--bp-chalk)]">
                          <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">
                            {messages.languagesSection.tableHeaders.language}
                          </th>
                          <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">
                            {messages.languagesSection.tableHeaders.status}
                          </th>
                          <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">
                            {messages.languagesSection.tableHeaders.bridge}
                          </th>
                          <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">
                            {messages.languagesSection.tableHeaders.driver}
                          </th>
                          <th className="px-3.5 py-3 border-r border-[var(--bp-line-mid)] font-semibold">
                            {messages.languagesSection.tableHeaders.switching}
                          </th>
                          <th className="px-3.5 py-3 font-semibold">{messages.languagesSection.tableHeaders.guide}</th>
                        </tr>
                      </thead>
                      <tbody>
                        {filteredLanguages.map((lang) => {
                          const locRow = messages.languagesSection.rows[lang.name] ?? lang;
                          return (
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
                                  {messages.languagesSection.statusLabels[lang.status]}
                                </span>
                              </td>
                              <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-chalk-dim)]">
                                {lang.bridge}
                              </td>
                              <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-chalk-dim)]">
                                {locRow.driver}
                              </td>
                              <td className="px-3.5 py-3 border-r border-[var(--bp-line-soft)] text-[var(--bp-muted)]">
                                {locRow.shadowEnable}
                              </td>
                              <td className="px-3.5 py-3">
                                <a
                                  href={lang.guideUrl}
                                  target="_blank"
                                  rel="noreferrer"
                                  className="text-[var(--bp-amber)] hover:text-[var(--bp-amber-hover)] underline underline-offset-4 whitespace-nowrap"
                                >
                                  {messages.languagesSection.guideLink} -&gt;
                                </a>
                              </td>
                            </tr>
                          );
                        })}
                      </tbody>
                    </table>
                  </div>

                  {/* Mobile Language Matrix Blocks */}
                  <div className="md:hidden space-y-3">
                    {filteredLanguages.map((lang) => {
                      const locRow = messages.languagesSection.rows[lang.name] ?? lang;
                      return (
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
                              {messages.languagesSection.statusLabels[lang.status]}
                            </span>
                          </div>
                          <div className="text-[var(--bp-chalk-dim)]">{lang.bridge}</div>
                          <div className="text-[var(--bp-muted)]">
                            {messages.languagesSection.driverPrefix} {locRow.driver}
                          </div>
                          <div className="flex items-center justify-between gap-2 pt-1">
                            <span className="text-[var(--bp-muted)]">
                              {messages.languagesSection.modePrefix} {locRow.shadowEnable}
                            </span>
                            <a
                              href={lang.guideUrl}
                              target="_blank"
                              rel="noreferrer"
                              className="py-1 text-[var(--bp-amber)] underline underline-offset-4"
                            >
                              {messages.languagesSection.guideLink} -&gt;
                            </a>
                          </div>
                        </article>
                      );
                    })}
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
                  {messages.commandsSection.title}
                </h2>
                <span className="font-mono text-xs text-[var(--bp-cyan)] tabular-nums" aria-live="polite">
                  {messages.commandsSection.showingPrefix} {filteredCommands.length}/{COMMANDS.length}{' '}
                  {messages.commandsSection.cliWord} · {filteredMcpTools.length}/{MCP_TOOLS.length}{' '}
                  {messages.commandsSection.mcpWord}
                </span>
              </div>

              <div className="p-4 sm:p-6 space-y-6">
                {/* Filter Bar + Search */}
                <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] p-3.5 space-y-3">
                  <div className="flex flex-col md:flex-row md:items-center justify-between gap-3">
                    <div
                      className="flex flex-wrap gap-1.5"
                      role="group"
                      aria-label={messages.commandsSection.phaseFilterAria}
                    >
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
                            {messages.commandsSection.phaseLabels[phase]} ({phaseCounts[phase]})
                          </button>
                        );
                      })}
                    </div>

                    <div className="flex items-center gap-2 w-full md:w-auto">
                      <label htmlFor="cmd-search" className="sr-only">
                        {messages.commandsSection.searchLabel}
                      </label>
                      <input
                        id="cmd-search"
                        type="search"
                        value={query}
                        onChange={(e) => setQuery(e.target.value)}
                        placeholder={messages.commandsSection.searchPlaceholder}
                        className="w-full md:w-72 min-h-[40px] px-3 rounded-[4px] border-[1.5px] border-[#B6CBE0] bg-[var(--bp-deep)] font-mono text-xs sm:text-sm text-[var(--bp-chalk)] placeholder:text-[var(--bp-muted)]"
                      />
                      {phaseFilter !== 'all' || query.trim() !== '' ? (
                        <button
                          type="button"
                          onClick={resetCommandFilters}
                          className="shrink-0 min-h-[40px] px-3 border border-[var(--bp-line-mid)] bg-[var(--bp-header)] font-mono text-xs text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] cursor-pointer"
                        >
                          {messages.commandsSection.reset}
                        </button>
                      ) : null}
                    </div>
                  </div>
                </div>

                {/* CLI Commands Ledger */}
                {filteredCommands.length === 0 ? (
                  <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] p-6 text-center space-y-3">
                    <p className="font-mono text-sm text-[var(--bp-chalk-dim)] m-0">
                      {messages.commandsSection.emptyCommandsPrefix} &quot;{query.trim() || phaseFilter}&quot;.
                    </p>
                    <button
                      type="button"
                      onClick={resetCommandFilters}
                      className="min-h-[40px] px-4 rounded-[4px] border border-[var(--bp-amber)] bg-[var(--bp-amber)] text-[var(--bp-amber-ink)] font-mono text-xs font-semibold cursor-pointer"
                    >
                      {messages.commandsSection.resetFilters}
                    </button>
                  </div>
                ) : (
                  <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] divide-y divide-[var(--bp-line-soft)]">
                    {filteredCommands.map((entry) => {
                      const copyId = `cmd-${entry.cmd}`;
                      const descText = messages.commandsSection.commands[entry.cmd] ?? entry.desc;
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
                              {renderInlineCode(descText)}
                            </p>
                          </div>
                          <button
                            type="button"
                            onClick={() => copyText(copyId, entry.cmd)}
                            className="self-start sm:self-center shrink-0 min-h-[36px] px-3 rounded-[4px] border border-[var(--bp-line-mid)] bg-[var(--bp-deep)] font-mono text-xs text-[var(--bp-chalk)] hover:border-[var(--bp-amber)] hover:text-[var(--bp-amber)] cursor-pointer bp-ease"
                          >
                            {copiedKey === copyId ? messages.hero.copied : messages.hero.copy}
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
                        {messages.commandsSection.mcpHeading}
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
                        {copiedKey === 'mcp-cmd' ? messages.hero.copied : messages.hero.copy}
                      </button>
                    </div>
                  </div>

                  {filteredMcpTools.length === 0 ? (
                    <div className="p-5 font-mono text-xs text-[var(--bp-muted)]">
                      {messages.commandsSection.emptyMcpPrefix} &quot;{query.trim()}&quot;.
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
              <div className="p-4 sm:p-6 grid grid-cols-1 md:grid-cols-[1.15fr_0.85fr] gap-5 items-center">
                <div className="space-y-3">
                  <div className="flex items-center gap-3">
                    <BrandMarkSvg className="w-8 h-7 shrink-0" />
                    <span className="font-prose font-medium text-lg text-[var(--bp-chalk)]">zig-anything</span>
                    <span className="font-mono text-xs text-[var(--bp-muted)]">{messages.footer.tagline}</span>
                  </div>
                  <div className="flex flex-wrap items-center gap-x-5 gap-y-2 font-mono text-xs">
                    <a
                      href="https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-anything/SKILL.md"
                      target="_blank"
                      rel="noreferrer"
                      className="text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] underline underline-offset-4"
                    >
                      {messages.hero.skillGuide}
                    </a>
                    <a
                      href="https://github.com/ctdoteam1110/Zig-anything/blob/main/skills/zig-install/SKILL.md"
                      target="_blank"
                      rel="noreferrer"
                      className="text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] underline underline-offset-4"
                    >
                      {messages.footer.zigInstallSkill}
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
                      {messages.footer.githubRepo}
                    </a>
                    <a
                      href="https://github.com/ctdoteam1110/Zig-anything/blob/main/docs/zig-vs-rust.md"
                      target="_blank"
                      rel="noreferrer"
                      className="text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] underline underline-offset-4"
                    >
                      Zig vs Rust
                    </a>
                    <a
                      href={assetUrl('llms.txt')}
                      className="text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] underline underline-offset-4"
                    >
                      llms.txt
                    </a>
                    <a
                      href={assetUrl('sitemap/')}
                      className="text-[var(--bp-chalk-dim)] hover:text-[var(--bp-amber)] underline underline-offset-4"
                    >
                      Sitemap
                    </a>
                  </div>
                </div>

                <div className="border-[1.5px] border-[var(--bp-line)] bg-[var(--bp-panel)] font-mono text-xs tabular-nums">
                  <div className="grid grid-cols-2 border-b border-[var(--bp-line-mid)]">
                    <span className="px-3 py-2 border-r border-[var(--bp-line-mid)] text-[var(--bp-muted)]">
                      {messages.footer.drawingIdLabel}
                    </span>
                    <span className="px-3 py-2 text-[var(--bp-chalk)] font-semibold">ZA-0.16.0</span>
                  </div>
                  <div className="grid grid-cols-2 border-b border-[var(--bp-line-mid)]">
                    <span className="px-3 py-2 border-r border-[var(--bp-line-mid)] text-[var(--bp-muted)]">
                      {messages.footer.verificationLabel}
                    </span>
                    <span className="px-3 py-2 text-[var(--bp-cyan)]">{messages.footer.verificationValue}</span>
                  </div>
                  <div className="grid grid-cols-2 border-b border-[var(--bp-line-mid)]">
                    <span className="px-3 py-2 border-r border-[var(--bp-line-mid)] text-[var(--bp-muted)] flex items-center">
                      {messages.footer.localeLabel}
                    </span>
                    <div
                      role="group"
                      aria-label={messages.languageSwitcherLabel}
                      className="px-2 py-1.5 flex flex-wrap gap-1.5"
                    >
                      {LOCALES.map((item) => {
                        const active = item.code === locale;
                        return (
                          <button
                            key={`ft-${item.code}`}
                            type="button"
                            aria-pressed={active}
                            aria-label={item.nativeName}
                            onClick={() => void switchLocale(item.code)}
                            className={`px-1.5 py-0.5 border font-mono text-[11px] cursor-pointer transition-colors ${
                              active
                                ? 'bg-[var(--bp-amber)] text-[var(--bp-amber-ink)] border-[var(--bp-amber)] font-semibold'
                                : 'bg-[var(--bp-deep)] text-[var(--bp-chalk-dim)] border-[var(--bp-line-soft)] hover:text-[var(--bp-amber)]'
                            }`}
                          >
                            {item.shortLabel}
                          </button>
                        );
                      })}
                    </div>
                  </div>
                  <div className="grid grid-cols-2">
                    <span className="px-3 py-2 border-r border-[var(--bp-line-mid)] text-[var(--bp-muted)]">
                      {messages.footer.navigationLabel}
                    </span>
                    <a
                      href="#top"
                      className="px-3 py-2 text-[var(--bp-amber)] hover:text-[var(--bp-amber-hover)] no-underline"
                    >
                      {messages.footer.backToTop} ^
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
