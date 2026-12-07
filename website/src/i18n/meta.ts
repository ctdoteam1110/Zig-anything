import type { Locale } from './types';

export const SITE_BASE_URL = 'https://ctdoteam1110.github.io/Zig-anything/';
export const REPO_URL = 'https://github.com/ctdoteam1110/Zig-anything';
export const RELEASE_URL = 'https://github.com/ctdoteam1110/Zig-anything/releases/tag/v0.1.0';
export const OG_IMAGE_VERSION = '2';

export interface LocaleFaqItem {
  question: string;
  answer: string;
}

export interface LocaleHowToStep {
  name: string;
  text: string;
}

export interface LocaleSeoMeta {
  title: string;
  description: string;
  keywords: string[];
  ogImageAlt: string;
  headline: string;
  noscriptLead: string;
  howToName: string;
  howToSteps: LocaleHowToStep[];
  faq: LocaleFaqItem[];
}

export const LOCALE_SEO: Record<Locale, LocaleSeoMeta> = {
  en: {
    title: 'Zig Anything — Port to Zig. Prove Behavior Matches.',
    description:
      'Port your app to Zig (0.16+) with your coding agent, and prove the port still behaves the same. Pure Zig, WASM & C-ABI bridges, 14-point gate, MCP server.',
    keywords: [
      'zig-anything',
      'Zig 0.16',
      'port to Zig',
      'TypeScript to Zig',
      'Python to Zig',
      'C to Zig',
      'WASM bridge',
      'C ABI bridge',
      'behavioral equivalence testing',
      'anti-cheat gate',
      'MCP server',
      'coding agent tool',
      'differential fuzzing',
    ],
    ogImageAlt:
      'Zig Anything blueprint summary card: Port to Zig, Prove Behavior Matches — 14/14 anti-cheat gate, 38/38 selftest, 32 MCP tools, zero Cargo.',
    headline: 'PORT TO ZIG. PROVE BEHAVIOR MATCHES.',
    noscriptLead:
      'Zig Anything is a local-only, pure Zig 0.16.0 CLI and 32-tool MCP stdio verification harness that records runtime behavior from TypeScript, Python, or C into SHA-256 locked cases.jsonl and gates every src/port.zig rewrite through 14 anti-cheat checks.',
    howToName: 'How to port and verify a module in Zig 0.16 with zig-anything',
    howToSteps: [
      {
        name: 'Analyze units and risks',
        text: 'Run zig-anything analyze to rank portable units, SCC dependency waves, and 36 semantic traps without spending LLM tokens.',
      },
      {
        name: 'Scaffold WASM or C-ABI bridge',
        text: 'Run zig-anything bridge to generate build.zig, .zigversion, src/ffi.zig, stub src/port.zig, and host wrapper glue.',
      },
      {
        name: 'Record ground-truth behavior',
        text: 'Run zig-anything record to execute the original code twice on boundary traps and tests, locking cases.jsonl with SHA-256 recorded-from.json.',
      },
      {
        name: 'Implement pure Zig 0.16 in src/port.zig',
        text: 'Write or let your coding agent write clean Zig 0.16 inside src/port.zig without touching generated FFI harnesses.',
      },
      {
        name: 'Pass the 14-point anti-cheat gate',
        text: 'Run zig-anything gate to verify formatting, unit tests, anti-cheat guards (literals, spawns, runtime, size), N/N diff parity, and live held-out fuzzing.',
      },
      {
        name: 'Enable callers with reversible kill switch',
        text: 'Run zig-anything enable to bind callers while preserving ZIG_ANYTHING_UNIT_<NAME>=original and byte-for-byte disable rollback.',
      },
    ],
    faq: [
      {
        question: 'Does zig-anything translate code automatically?',
        answer:
          'No. Coding agents or developers write pure Zig 0.16 in src/port.zig. zig-anything supplies ground-truth recording, WASM32 and C-ABI bridge scaffolding, differential replay, fuzzing, benchmarking, and the 14-point gate.',
      },
      {
        question: 'How does the 14-point anti-cheat gate prove behavioral parity?',
        answer:
          'src/gate.zig checks formatting, build health, preserved test/assertion counts, no stubs or unmarked unsafe code, no copied literals from cases.jsonl, no external spawns or recording reads, SHA-256 origin-lock integrity, error paths, exact diff match, size caps, and live held-out fuzz inputs — audited by a 38/38 selftest across 13 planted fault classes.',
      },
      {
        question: 'Which source languages and bridges are supported?',
        answer:
          'TypeScript/JavaScript (wasm32-freestanding + Node WebAssembly), Python (host DLL/SO/dylib + ctypes), and C (direct C ABI + zig cc -ffp-contract=off) are Verified end-to-end; Go, Ruby, Java, Kotlin, PHP, C#, Swift, and PowerShell are Scaffolded.',
      },
      {
        question: 'How does zig-anything mitigate Zig weaknesses compared to Rust?',
        answer:
          'It uses std.testing.allocator (DebugAllocator) and request-scoped ArenaAllocators with -Dsanitize-c and -Dsanitize-thread, pins Zig 0.16.0 across .zigversion and mise.toml while isolating std.Io in src/compat.zig, maps dependencies to mature C libraries via @cImport, and guides std.Io.Threaded/Evented concurrency and comptime or ptr+vtable polymorphism.',
      },
      {
        question: 'Can I roll back a Zig port after enabling it?',
        answer:
          'Yes. Run zig-anything disable <pkg> to restore original source files byte-for-byte, or override at runtime using ZIG_ANYTHING_MODE=old or ZIG_ANYTHING_UNIT_<NAME>=original.',
      },
    ],
  },
  vi: {
    title: 'Zig Anything — Chuyển sang Zig. Chứng minh hành vi khớp.',
    description:
      'Chuyển mã nguồn TypeScript, Python hoặc C sang Zig 0.16+ cùng coding agent và chứng minh hành vi khớp tuyệt đối. Thuần Zig, bridge WASM & C-ABI, gate 14 điểm, máy chủ MCP 32 tool.',
    keywords: [
      'zig-anything',
      'Zig 0.16',
      'chuyển sang Zig',
      'TypeScript sang Zig',
      'Python sang Zig',
      'C sang Zig',
      'bridge WASM',
      'bridge C-ABI',
      'kiểm chứng hành vi',
      'gate 14 điểm',
      'máy chủ MCP',
      'fuzzing đối chiếu',
    ],
    ogImageAlt:
      'Thẻ bản vẽ kỹ thuật Zig Anything tiếng Việt: Port sang Zig, chứng minh hành vi khớp — Gate 14/14, Selftest 38/38, 32 công cụ MCP, không Cargo.',
    headline: 'PORT SANG ZIG. CHỨNG MINH HÀNH VI KHỚP.',
    noscriptLead:
      'Zig Anything là công cụ CLI và máy chủ MCP 32 tool viết thuần Zig 0.16.0 chạy cục bộ, ghi lại hành vi thực thi TypeScript, Python hoặc C vào cases.jsonl khóa SHA-256 và kiểm soát mọi bản port src/port.zig qua 14 chốt chống gian lận.',
    howToName: 'Quy trình 6 bước chuyển mã nguồn sang Zig 0.16 và kiểm chứng với zig-anything',
    howToSteps: [
      {
        name: 'Phân tích đơn vị và rủi ro (analyze)',
        text: 'Chạy zig-anything analyze để xếp hạng các hàm có thể port, thứ tự phụ thuộc SCC và 36 bẫy ngữ nghĩa mà không tốn LLM token.',
      },
      {
        name: 'Tạo khung bridge WASM hoặc C-ABI (bridge)',
        text: 'Chạy zig-anything bridge để sinh sẵn build.zig, .zigversion, src/ffi.zig, stub src/port.zig và lớp kết nối phía ngôn ngữ gốc.',
      },
      {
        name: 'Ghi bản ghi hành vi chuẩn (record)',
        text: 'Chạy zig-anything record hai lần trên bộ test bẫy biên và khóa kết quả vào cases.jsonl cùng chữ ký SHA-256 recorded-from.json.',
      },
      {
        name: 'Viết thuần Zig 0.16 trong src/port.zig',
        text: 'Lập trình viên hoặc coding agent hiện thực hóa thuần Zig 0.16 duy nhất trong tệp src/port.zig.',
      },
      {
        name: 'Vượt qua gate 14 chốt chống gian lận',
        text: 'Chạy zig-anything gate để kiểm tra định dạng, unit test, chống copy literal/gọi shell/đọc bản ghi, đối chiếu diff N/N và fuzzing held-out trực tiếp.',
      },
      {
        name: 'Bật sử dụng kèm công tắc đảo ngược an toàn',
        text: 'Chạy zig-anything enable để nối caller sang Zig với công tắc ngắt ZIG_ANYTHING_UNIT_<NAME>=original và hoàn nguyên từng byte qua disable.',
      },
    ],
    faq: [
      {
        question: 'zig-anything có tự động dịch mã nguồn không?',
        answer:
          'Không. Bạn hoặc coding agent tự viết mã Zig 0.16 sạch trong src/port.zig. zig-anything lo phần ghi chuẩn hành vi gốc, dựng khung WASM/C-ABI, chạy diff đối chiếu, fuzzing, benchmark và cổng kiểm soát 14 điểm.',
      },
      {
        question: 'Gate 14 điểm chống gian lận bảo đảm hành vi khớp bằng cách nào?',
        answer:
          'src/gate.zig kiểm tra zig fmt, build, số lượng test/assertion, cấm stub/unsafe không chú thích, cấm copy literal từ cases.jsonl, cấm gọi process/đọc file ghi, khóa SHA-256 nguồn gốc, kiểm tra nhánh lỗi, khớp 100% diff, giới hạn kích thước và fuzzing held-out — được kiểm chứng qua selftest 38/38.',
      },
      {
        question: 'Hỗ trợ những ngôn ngữ nào?',
        answer:
          'TypeScript/JS (wasm32-freestanding + Node WebAssembly), Python (DLL/SO/dylib + ctypes) và C (C-ABI trực tiếp với -ffp-contract=off) đã kiểm chứng hoàn chỉnh; Go, Ruby, Java, Kotlin, PHP, C#, Swift và PowerShell đã có khung scaffold.',
      },
      {
        question: 'zig-anything khắc phục các điểm yếu của Zig so với Rust như thế nào?',
        answer:
          'Dùng std.testing.allocator (DebugAllocator), ArenaAllocator theo request cùng -Dsanitize-c/-Dsanitize-thread; ghim Zig 0.16.0 trong .zigversion và mise.toml kèm wrapper src/compat.zig; ưu tiên @cImport các thư viện C chín muồi; và cung cấp mẫu std.Io.Threaded/Evented cùng comptime hoặc ptr+vtable.',
      },
      {
        question: 'Có thể quay lại mã nguồn gốc sau khi bật bản Zig không?',
        answer:
          'Có. Chạy zig-anything disable <pkg> để khôi phục tệp gốc từng byte một, hoặc đặt ZIG_ANYTHING_MODE=old hay ZIG_ANYTHING_UNIT_<NAME>=original khi chạy.',
      },
    ],
  },
  ja: {
    title: 'Zig Anything — Zigへ移植。挙動の一致を証明。',
    description:
      'TypeScript・Python・Cの既存コードをコーディングエージェントとZig 0.16+へ移植し、元の挙動と一致することをローカル検証。WASM/C-ABIブリッジ、14項目ゲート、32ツールMCPサーバー搭載。',
    keywords: [
      'zig-anything',
      'Zig 0.16',
      'Zig 移植',
      'TypeScript Zig',
      'Python Zig',
      'C言語 Zig',
      'WASM ブリッジ',
      'C-ABI ブリッジ',
      '等価性検証',
      '不正防止ゲート',
      'MCP サーバー',
      '差分ファジング',
    ],
    ogImageAlt:
      'Zig Anything 日本語設計ブループリント: Zigへ移植し挙動の一致を証明 — 14項目ゲート・自己テスト38/38・32ツールMCP・Cargo不要。',
    headline: 'ZIGへ移植。挙動の一致を証明。',
    noscriptLead:
      'Zig Anythingは、TypeScript・Python・Cの実行結果をSHA-256ロック付きcases.jsonlに記録し、単一ファイルsrc/port.zigの移植を14項目の不正防止ゲートでローカル検証する純粋Zig 0.16.0製CLI＆32ツールMCPサーバーです。',
    howToName: 'zig-anythingでZig 0.16へ移植・検証する6ステップ',
    howToSteps: [
      {
        name: '移植対象とリスクの解析 (analyze)',
        text: 'zig-anything analyzeを実行し、LLMトークンを使わずに移植単位、SCC依存順序、36種の意味的リスクを抽出します。',
      },
      {
        name: 'WASM / C-ABIブリッジ生成 (bridge)',
        text: 'zig-anything bridgeでbuild.zig、.zigversion、src/ffi.zig、src/port.zig雛形とホスト側ラッパーを生成します。',
      },
      {
        name: '元コードの挙動を記録 (record)',
        text: 'zig-anything recordで境界ケースとテストを2回実行し、cases.jsonlとSHA-256署名recorded-from.jsonをロックします。',
      },
      {
        name: 'src/port.zigに純粋なZig 0.16を実装',
        text: '開発者またはコーディングエージェントがsrc/port.zigのみに純粋なZig 0.16コードを記述します。',
      },
      {
        name: '14項目不正防止ゲートを通過 (gate)',
        text: 'zig-anything gateでfmt、ビルド、テスト数保持、リテラル直書き・外部プロセス起動・記録ファイル参照の禁止、全件一致、未知入力ファジングを検証します。',
      },
      {
        name: '可逆キルスイッチ付きで有効化 (enable)',
        text: 'zig-anything enableで呼び出し元を切り替え、ZIG_ANYTHING_UNIT_<NAME>=originalまたはdisableで即座に復元できます。',
      },
    ],
    faq: [
      {
        question: 'zig-anythingはコードを自動翻訳しますか？',
        answer:
          'いいえ。コーディングエージェントまたは開発者がsrc/port.zigにZigコードを書きます。zig-anythingは元挙動の記録、WASM/C-ABIブリッジ生成、差分再生、ファジング、ベンチマーク、14項目ゲートを提供します。',
      },
      {
        question: '14項目不正防止ゲートはどのように挙動の一致を証明しますか？',
        answer:
          'フォーマット・ビルド・テスト保持に加え、スタブ禁止、無許可unsafe禁止、記録リテラル埋め込み・子プロセス起動・記録ファイル読込の検知、SHA-256ロック検証、エラー経路・全件diff一致・サイズ上限・未知入力ファジングを実施し、38/38自己テストで検証済みです。',
      },
      {
        question: '対応している言語は何ですか？',
        answer:
          'TypeScript/JS（wasm32-freestanding）、Python（共有ライブラリ+ctypes）、C（直接C-ABI / -ffp-contract=off）が実証済みです。Go、Ruby、Java、Kotlin、PHP、C#、Swift、PowerShellもスキャフォールドに対応しています。',
      },
      {
        question: 'Rustと比較したZigの弱点にどう対処していますか？',
        answer:
          'DebugAllocator（std.testing.allocator）やリクエスト単位ArenaAllocatorとサニタイザ（-Dsanitize-c/-Dsanitize-thread）、.zigversion・mise.tomlによる0.16.0固定とcompat.zig分離、@cImportによるCライブラリ活用、std.Io並列化とcomptime/vtable設計で補完します。',
      },
      {
        question: '有効化した後に元のコードへ戻せますか？',
        answer:
          'はい。zig-anything disable <pkg>で元ファイルをバイト単位で復元でき、実行時はZIG_ANYTHING_MODE=oldまたはZIG_ANYTHING_UNIT_<NAME>=originalで即座に切り替えられます。',
      },
    ],
  },
  ko: {
    title: 'Zig Anything — Zig로 이식. 동작 일치를 증명.',
    description:
      '코딩 에이전트와 함께 TypeScript, Python, C 코드를 Zig 0.16+로 이식하고 기존 동작과의 일치를 로컬에서 증명하세요. 순수 Zig, WASM/C-ABI 브리지, 14단계 게이트, 32개 MCP 도구 제공.',
    keywords: [
      'zig-anything',
      'Zig 0.16',
      'Zig 이식',
      'TypeScript Zig',
      'Python Zig',
      'C Zig',
      'WASM 브리지',
      'C-ABI 브리지',
      '동작 일치 검증',
      '14단계 게이트',
      'MCP 서버',
      '차분 퍼징',
    ],
    ogImageAlt:
      'Zig Anything 한국어 청사진 요약 카드: Zig로 이식하고 동작 일치를 증명 — 14/14 게이트, 38/38 자체테스트, 32개 MCP 도구, Cargo 불필요.',
    headline: 'ZIG로 이식. 동작 일치를 증명.',
    noscriptLead:
      'Zig Anything은 TypeScript, Python, C의 실행 결과를 SHA-256으로 잠긴 cases.jsonl에 기록하고 단일 파일 src/port.zig 이식을 14가지 편법 방지 게이트로 로컬 검증하는 순수 Zig 0.16.0 CLI 및 32개 MCP 도구 서버입니다.',
    howToName: 'zig-anything으로 Zig 0.16 모듈을 이식하고 검증하는 6단계',
    howToSteps: [
      {
        name: '이식 대상 및 리스크 분석 (analyze)',
        text: 'zig-anything analyze를 실행해 LLM 토큰 소모 없이 이식 후보, SCC 의존성 순서, 36가지 의미적 위험을 분석합니다.',
      },
      {
        name: 'WASM 또는 C-ABI 브리지 스캐폴딩 (bridge)',
        text: 'zig-anything bridge로 build.zig, .zigversion, src/ffi.zig, src/port.zig 스텁 및 호스트 래퍼를 생성합니다.',
      },
      {
        name: '원본 동작 및 경계 케이스 기록 (record)',
        text: 'zig-anything record로 원본 코드를 경계 함정 입력에 2회 실행해 cases.jsonl과 SHA-256 잠금 파일 recorded-from.json을 저장합니다.',
      },
      {
        name: 'src/port.zig에 순수 Zig 0.16 구현',
        text: '개발자 또는 코딩 에이전트가 단일 파일 src/port.zig에만 순수 Zig 0.16 코드를 작성합니다.',
      },
      {
        name: '14단계 편법 방지 게이트 통과 (gate)',
        text: 'zig-anything gate로 포매팅, 빌드, 테스트 수 유지, 하드코딩 리터럴·외부 실행·기록 파일 읽기 차단, N/N diff 일치, 실시간 퍼징을 검증합니다.',
      },
      {
        name: '가역 킬 스위치로 호출부 전환 (enable)',
        text: 'zig-anything enable로 호출부를 연결하며 ZIG_ANYTHING_UNIT_<NAME>=original 또는 disable로 바이트 단위 복원이 가능합니다.',
      },
    ],
    faq: [
      {
        question: 'zig-anything이 코드를 자동으로 번역해 주나요?',
        answer:
          '아니요. 코딩 에이전트나 개발자가 src/port.zig에 직접 Zig 코드를 작성합니다. zig-anything은 원본 동작 기록, WASM/C-ABI 브리지 생성, diff 검증, 퍼징, 벤치마크 및 14단계 게이트를 제공합니다.',
      },
      {
        question: '14단계 편법 방지 게이트는 어떻게 동작 일치를 증명하나요?',
        answer:
          '포매팅·빌드·테스트 축소 방지뿐만 아니라 스텁·무단 unsafe·기록 리터럴 복사·외부 프로세스 실행·기록 파일 참조를 차단하고, SHA-256 잠금, 오류 경로, 전수 diff, 크기 제한, 미지 입력 퍼징까지 검사하며 38/38 자체테스트로 검증되었습니다.',
      },
      {
        question: '어떤 언어와 브리지를 지원하나요?',
        answer:
          'TypeScript/JS(wasm32-freestanding + Node WebAssembly), Python(DLL/SO/dylib + ctypes), C(직접 C-ABI + -ffp-contract=off)가 종단간 검증되었으며 Go, Ruby, Java, Kotlin, PHP, C#, Swift, PowerShell 스캐폴드를 제공합니다.',
      },
      {
        question: 'Rust 대비 Zig의 약점을 어떻게 보완하나요?',
        answer:
          'std.testing.allocator(DebugAllocator)와 요청 단위 ArenaAllocator 및 -Dsanitize-c/-Dsanitize-thread를 활용하고, .zigversion·mise.toml에 Zig 0.16.0을 고정하며 src/compat.zig로 std.Io 변경을 격리하고 @cImport와 std.Io·comptime/vtable 패턴을 안내합니다.',
      },
      {
        question: 'Zig 포트를 적용한 뒤 원본으로 되돌릴 수 있나요?',
        answer:
          '네. zig-anything disable <pkg>로 원본 파일을 바이트 단위로 복원하거나, 실행 시 ZIG_ANYTHING_MODE=old 또는 ZIG_ANYTHING_UNIT_<NAME>=original을 설정할 수 있습니다.',
      },
    ],
  },
  zh: {
    title: 'Zig Anything — 迁移至 Zig。证明行为完全一致。',
    description:
      '借助编程 Agent 将 TypeScript、Python 或 C 代码迁移到纯 Zig 0.16+，并在本地通过 14 项防作弊门禁证明行为完全一致。内置 WASM/C-ABI 桥接与 32 工具 MCP 服务器。',
    keywords: [
      'zig-anything',
      'Zig 0.16',
      '迁移至 Zig',
      'TypeScript 转 Zig',
      'Python 转 Zig',
      'C 转 Zig',
      'WASM 桥接',
      'C-ABI 桥接',
      '行为等价验证',
      '14项防作弊门禁',
      'MCP 服务器',
      '差分模糊测试',
    ],
    ogImageAlt:
      'Zig Anything 中文工程蓝图摘要卡片：迁移至 Zig，证明行为完全一致 — 14/14 门禁、38/38 对抗自检、32 个 MCP 工具、零 Cargo。',
    headline: '迁移至 ZIG。证明行为完全一致。',
    noscriptLead:
      'Zig Anything 是完全用纯 Zig 0.16.0 编写的本地命令行与 32 工具 MCP 服务器：将 TypeScript、Python 或 C 的真实行为录制到受 SHA-256 锁定的 cases.jsonl，并通过 14 项防作弊门禁校验每一个 src/port.zig 实现。',
    howToName: '使用 zig-anything 将模块迁移到 Zig 0.16 并验证一致性的 6 个步骤',
    howToSteps: [
      {
        name: '分析可迁移单元与语义风险 (analyze)',
        text: '运行 zig-anything analyze，无需消耗 LLM token 即可排出可迁移函数、SCC 依赖波次及 36 项语义风险。',
      },
      {
        name: '生成 WASM 或 C-ABI 桥接骨架 (bridge)',
        text: '运行 zig-anything bridge 自动生成 build.zig、.zigversion、src/ffi.zig、src/port.zig 占位文件与宿主胶水层。',
      },
      {
        name: '录制原始行为真值 (record)',
        text: '运行 zig-anything record 在边界陷阱与用例上双次执行原代码，锁定 cases.jsonl 与 SHA-256 校验文件 recorded-from.json。',
      },
      {
        name: '在 src/port.zig 编写纯 Zig 0.16 实现',
        text: '由开发者或编程 Agent 仅在单文件 src/port.zig 中实现纯 Zig 0.16 逻辑。',
      },
      {
        name: '通过 14 项防作弊门禁 (gate)',
        text: '运行 zig-anything gate 校验格式、编译、测试数量、禁用占位符/未标注 unsafe/复制录制字面量/调用外部进程/读取录制文件，并执行全量 diff 与实时随机测试。',
      },
      {
        name: '启用并通过可逆开关保护 (enable)',
        text: '运行 zig-anything enable 切换调用方，并保留 ZIG_ANYTHING_UNIT_<NAME>=original 运行时熔断与 disable 逐字节还原。',
      },
    ],
    faq: [
      {
        question: 'zig-anything 会自动把代码翻译成 Zig 吗？',
        answer:
          '不会。由您的编程 Agent 或您本人在 src/port.zig 中编写纯 Zig 代码；zig-anything 负责原始行为录制、WASM/C-ABI 桥接生成、差分回放、模糊测试、基准测试和 14 项门禁校验。',
      },
      {
        question: '14 项防作弊门禁如何防止 AI 投机取巧并证明等价？',
        answer:
          'src/gate.zig 会检查代码格式、构建、单元测试数量不减、禁用 TODO/未标注 unsafe、禁止硬编码录制字面量/派生子进程/读取 cases.jsonl、校验 SHA-256 来源锁、错误路径、全量 diff 匹配、体积上限与实时盲测用例，并经 38/38 对抗自检验证。',
      },
      {
        question: '目前支持哪些源语言与桥接方式？',
        answer:
          'TypeScript/JS（wasm32-freestanding + Node WebAssembly）、Python（原生动态库 + ctypes）与 C（直连 C-ABI + -ffp-contract=off）已完整验证；Go、Ruby、Java、Kotlin、PHP、C#、Swift、PowerShell 已提供脚手架模板。',
      },
      {
        question: 'zig-anything 如何弥补 Zig 相对于 Rust 的短板？',
        answer:
          '在测试和 FFI 中默认结合 DebugAllocator 与按请求作用域的 ArenaAllocator，并在 build.zig 暴露 -Dsanitize-c/-Dsanitize-thread；通过 .zigversion 与 mise.toml 锁定 Zig 0.16.0 并用 src/compat.zig 隔离 std.Io；引导通过 @cImport 复用成熟 C 库以及 std.Io 并发与 comptime/vtable 多态模式。',
      },
      {
        question: '启用 Zig 实现后还能回滚到原版吗？',
        answer:
          '可以。运行 zig-anything disable <pkg> 即可按字节恢复原始代码，或在运行时设置 ZIG_ANYTHING_MODE=old / ZIG_ANYTHING_UNIT_<NAME>=original 即刻回切。',
      },
    ],
  },
};
