# Zig Anything (हिन्दी)

अपने ऐप को एक-एक हिस्से करके Zig (0.16+) में पोर्ट करें और हर कदम पर मूल व्यवहार के समान होना सिद्ध करें। शुद्ध Zig 0.16 में निर्मित, WASM32 और C-ABI ब्रिज तथा 14 Gate जाँचों सहित।

## Quick Commands
```sh
zig build -Doptimize=ReleaseFast
zig-anything analyze <repo>
zig-anything bridge <repo> <unit>
zig-anything record <pkg>
zig-anything build <pkg>
zig-anything diff <pkg>
zig-anything gate <pkg>
zig-anything selftest
```

Full documentation: [README.md](../README.md) · [How it works](./how-it-works.md)

