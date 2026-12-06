# Whole-App Migration Guide

See also `skills/zig-anything/whole-app.md`.

1. Run `zig-anything analyze <repo> --whole-app -o plan.md`.
2. Record CLI or HTTP server traffic with `zig-anything app record <repo> -- <cmd>`.
3. Generate the Zig front-door executable with `zig-anything app front-door <repo>` and confirm `zig-anything app replay <repo>` passes at 100%.
4. Port individual units, pass `zig-anything gate`, then wire each into `zig/app` via `zig-anything app wire <repo> <unit-pkg> --command <cmd>`.
5. Verify obligations (`zig-anything obligations <repo> --evidence` and `--check`), waive/attest only with user approval, and run `zig-anything app lift <repo>`.
6. Monitor ongoing upstream changes with `zig-anything map --check` and `zig-anything app drift`.
