import type { Locale } from './types';

export const LOCALE_SEO: Record<Locale, { title: string; description: string }> = {
  en: {
    title: 'Zig Anything — Port to Zig. Prove Behavior Matches.',
    description:
      'Port your app to Zig (0.16+) with your coding agent, and prove the port still behaves the same. Pure Zig, WASM & C-ABI bridges, 14-point gate, MCP server.',
  },
  vi: {
    title: 'Zig Anything — Chuyển sang Zig. Chứng minh hành vi khớp.',
    description:
      'Chuyển mã nguồn TypeScript, Python hoặc C sang Zig 0.16+ cùng coding agent và chứng minh hành vi khớp tuyệt đối. Thuần Zig, bridge WASM & C-ABI, gate 14 điểm, máy chủ MCP 32 tool.',
  },
  ja: {
    title: 'Zig Anything — Zigへ移植。挙動の一致を証明。',
    description:
      'TypeScript・Python・Cの既存コードをコーディングエージェントとZig 0.16+へ移植し、元の挙動と一致することをローカル検証。WASM/C-ABIブリッジ、14項目ゲート、32ツールMCPサーバー搭載。',
  },
  ko: {
    title: 'Zig Anything — Zig로 이식. 동작 일치를 증명.',
    description:
      '코딩 에이전트와 함께 TypeScript, Python, C 코드를 Zig 0.16+로 이식하고 기존 동작과의 일치를 로컬에서 증명하세요. 순수 Zig, WASM/C-ABI 브리지, 14단계 게이트, 32개 MCP 도구 제공.',
  },
  zh: {
    title: 'Zig Anything — 迁移至 Zig。证明行为完全一致。',
    description:
      '借助编程 Agent 将 TypeScript、Python 或 C 代码迁移到纯 Zig 0.16+，并在本地通过 14 项防作弊门禁证明行为完全一致。内置 WASM/C-ABI 桥接与 32 工具 MCP 服务器。',
  },
};
