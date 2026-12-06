const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const port_mod = b.addModule("port", .{
        .root_source_file = b.path("src/port.zig"),
        .target = target,
        .optimize = optimize,
    });

    const wasm_target = b.resolveTargetQuery(.{
        .cpu_arch = .wasm32,
        .os_tag = .freestanding,
    });
    const wasm_opt = b.option(std.builtin.OptimizeMode, "wasm-optimize", "Optimize mode for wasm") orelse .ReleaseSmall;
    const wasm_port = b.createModule(.{
        .root_source_file = b.path("src/port.zig"),
        .target = wasm_target,
        .optimize = wasm_opt,
    });
    const wasm_exe = b.addExecutable(.{
        .name = "fuzzy_zig",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/ffi.zig"),
            .target = wasm_target,
            .optimize = wasm_opt,
            .imports = &.{
                .{ .name = "port", .module = wasm_port },
            },
        }),
    });
    wasm_exe.entry = .disabled;
    wasm_exe.rdynamic = true;
    b.installArtifact(wasm_exe);

    const port_tests = b.addTest(.{
        .root_module = port_mod,
    });
    const run_tests = b.addRunArtifact(port_tests);
    const test_step = b.step("test", "Run port unit tests");
    test_step.dependOn(&run_tests.step);
}
