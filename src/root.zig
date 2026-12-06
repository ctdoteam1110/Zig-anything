pub const fs_util = @import("fs_util.zig");
pub const lang = @import("lang.zig");
pub const risks = @import("risks.zig");
pub const packages = @import("packages.zig");
pub const codec = @import("codec.zig");
pub const state = @import("state.zig");
pub const audit = @import("audit.zig");
pub const rules = @import("rules.zig");
pub const parser = @import("parser.zig");
pub const analyze = @import("analyze.zig");
pub const recording = @import("recording.zig");
pub const codegen = @import("codegen.zig");
pub const bridge = @import("bridge.zig");
pub const mismatch = @import("mismatch.zig");
pub const fuzz = @import("fuzz.zig");
pub const harness = @import("harness.zig");
pub const shadow = @import("shadow.zig");
pub const enable = @import("enable.zig");
pub const gate = @import("gate.zig");
pub const selftest = @import("selftest.zig");
pub const card = @import("card.zig");
pub const report = @import("report.zig");
pub const port_map = @import("port_map.zig");
pub const profile = @import("profile.zig");
pub const go = @import("go.zig");
pub const obligations = @import("obligations.zig");
pub const app = @import("app.zig");
pub const spec = @import("spec.zig");
pub const package = @import("package.zig");
pub const clean = @import("clean.zig");
pub const doctor = @import("doctor.zig");
pub const setup = @import("setup.zig");
pub const mcp = @import("mcp.zig");

test {
    @import("std").testing.refAllDecls(@This());
}
