import type { GateCheck, InstallTab, Phase, TranscriptTab } from '../data';

export type Locale = 'en' | 'vi' | 'ja' | 'ko' | 'zh';

export interface LocaleInfo {
  code: Locale;
  shortLabel: string;
  nativeName: string;
  htmlLang: string;
  hrefLang: string;
  pathSegment: string;
  ogLocale: string;
  ogImage: string;
}

export const LOCALES: readonly LocaleInfo[] = [
  { code: 'en', shortLabel: 'EN', nativeName: 'English', htmlLang: 'en', hrefLang: 'en', pathSegment: '', ogLocale: 'en_US', ogImage: 'og/og-en.png' },
  { code: 'vi', shortLabel: 'VI', nativeName: 'Tiếng Việt', htmlLang: 'vi', hrefLang: 'vi', pathSegment: 'vi', ogLocale: 'vi_VN', ogImage: 'og/og-vi.png' },
  { code: 'ja', shortLabel: 'JA', nativeName: '日本語', htmlLang: 'ja', hrefLang: 'ja', pathSegment: 'ja', ogLocale: 'ja_JP', ogImage: 'og/og-ja.png' },
  { code: 'ko', shortLabel: 'KO', nativeName: '한국어', htmlLang: 'ko', hrefLang: 'ko', pathSegment: 'ko', ogLocale: 'ko_KR', ogImage: 'og/og-ko.png' },
  { code: 'zh', shortLabel: 'ZH', nativeName: '中文', htmlLang: 'zh-CN', hrefLang: 'zh-Hans', pathSegment: 'zh', ogLocale: 'zh_CN', ogImage: 'og/og-zh.png' },
] as const;

export interface Messages {
  metaTitle: string;
  metaDescription: string;
  skipToContent: string;
  heroAriaLabel: string;
  homeAriaLabel: string;
  drawingId: string;
  navPrimaryAria: string;
  navProof: string;
  navGate: string;
  navLanguages: string;
  navCommands: string;
  navGitHub: string;
  languageSwitcherLabel: string;
  verifiedSealAlt: string;
  flowSchematicAlt: string;
  hero: {
    headlineLine1: string;
    headlineLine2: string;
    body: string;
    skillGuide: string;
    titleBlockLabel: string;
    dwgCode: string;
    installTabsAria: string;
    downloadRelease: string;
    copy: string;
    copied: string;
    copyFailed: string;
    copySnippetSuffix: string;
    copiedAnnouncement: string;
    flowAriaLabel: string;
    stageOriginal: string;
    stageRecordLine1: string;
    stageRecordLine2: string;
    stagePort: string;
    stageGateLine1: string;
    stageGateLine2: string;
    stageSwitchLine1: string;
    stageSwitchLine2: string;
    calloutFuzzyMetric: string;
    calloutColorsysMetric: string;
    calloutCmathMetric: string;
    calloutSelftestMetric: string;
    foldDemosTitle: string;
    foldJumpAria: string;
    foldColTarget: string;
    foldColSource: string;
    foldColCases: string;
    foldColGate: string;
  };
  demosSection: {
    mobileTitle: string;
    sectionMeta: string;
    tableHeaders: {
      target: string;
      source: string;
      bridge: string;
      recorded: string;
      heldOut: string;
      gate: string;
      singleCallNote: string;
      artifacts: string;
    };
    mobileRecordedLabel: string;
    mobileHeldOutLabel: string;
    selftestSource: string;
    selftestBridge: string;
    selftestRecorded: string;
    selftestHeldOut: string;
    selftestNote: string;
    viewTranscript: string;
    batchNoteBefore: string;
    batchNoteMiddle: string;
    batchNoteAfter: string;
    clearHighlight: string;
    completeSheetPrefix: string;
    fullTabsAria: string;
    copyFullSnippet: string;
    installTabs: Record<InstallTab['id'], { label: string; note: string }>;
    demos: Record<string, { recorded: string; heldOut: string; singleCallNote: string }>;
  };
  transcriptsSection: {
    title: string;
    meta: string;
    tabsAria: string;
    copyCommand: string;
    copiedCommand: string;
    badges: Record<TranscriptTab['id'], string>;
    tabs: Record<TranscriptTab['id'], { label: string; summary: string }>;
  };
  gateSection: {
    title: string;
    activeCheckPrefix: string;
    leadBefore: string;
    leadAfter: string;
    checksUnit: string;
    groups: Record<GateCheck['group'], string>;
    checkPrefix: string;
    enforcesLabel: string;
    failureLabel: string;
    selftestProofLabel: string;
    prevCheck: string;
    nextCheck: string;
    ofTotal: string;
    checks: Record<string, { enforces: string; caughtBySelftest: string }>;
  };
  languagesSection: {
    title: string;
    metaVerified: string;
    metaScaffolded: string;
    metaTotalLanguages: string;
    pipelineHeading: string;
    pipeline: Record<string, { role: string; detail: string }>;
    filterAria: string;
    filterAll: string;
    filterVerified: string;
    filterScaffolded: string;
    statusDocLink: string;
    tableHeaders: {
      language: string;
      status: string;
      bridge: string;
      driver: string;
      switching: string;
      guide: string;
    };
    statusLabels: {
      Verified: string;
      Scaffolded: string;
    };
    driverPrefix: string;
    modePrefix: string;
    guideLink: string;
    rows: Record<string, { driver: string; shadowEnable: string }>;
  };
  commandsSection: {
    title: string;
    showingPrefix: string;
    cliWord: string;
    mcpWord: string;
    phaseFilterAria: string;
    phaseLabels: Record<'all' | Phase, string>;
    searchLabel: string;
    searchPlaceholder: string;
    reset: string;
    resetFilters: string;
    emptyCommandsPrefix: string;
    emptyMcpPrefix: string;
    mcpHeading: string;
    commands: Record<string, string>;
  };
  footer: {
    tagline: string;
    zigInstallSkill: string;
    githubRepo: string;
    drawingIdLabel: string;
    verificationLabel: string;
    verificationValue: string;
    localeLabel: string;
    navigationLabel: string;
    backToTop: string;
  };
}
