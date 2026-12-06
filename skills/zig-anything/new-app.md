# A new app in Zig, spec first

When there is no original codebase, approved cases under `spec/cases/` are the ground truth.

## Workflow

1. **Scaffold**:
   ```sh
   zig-anything new <dir> [--name <bin>]
   ```
   Creates `build.zig`, `build.zig.zon`, `src/main.zig`, `spec/SPEC.md`, `spec/RULES.md`, `spec/cases/hello.toml`, `spec/cases/hello.stdout`.
2. **Write `spec/SPEC.md`** with the user: inputs, outputs, error messages/exit codes, out of scope, and open questions (`- [ ] ...`).
3. **Write cases & wait for user approval**:
   Author `<name>.toml` (`bin.name`, `args`, `status.code`), `<name>.stdout`, `<name>.stderr`, `<name>.stdin`. Ask the user to run:
   ```sh
   zig-anything spec approve <dir>
   ```
4. **Implement `src/main.zig`** (Zig 0.16 `pub fn main(init: std.process.Init) !u8`) until `spec check` passes:
   ```sh
   zig-anything spec check <dir>
   ```
   `spec check` builds with `zig build`, runs `zig fmt --check src`, runs `zig build test`, verifies every approved case hash matches, verifies zero unchecked `- [ ]` questions, and checks every case output and exit code.
