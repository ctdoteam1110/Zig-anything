const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const port_mod = b.addModule("port", .{
        .root_source_file = b.path("src/port.zig"),
        .target = target,
        .optimize = optimize,
    });

    const lib = b.addLibrary(.{
        .linkage = .dynamic,
        .name = "colorsys_demo_zig",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/ffi.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "port", .module = port_mod },
            },
        }),
    });
    b.installArtifact(lib);

    const port_tests = b.addTest(.{
        .root_module = port_mod,
    });
    const run_tests = b.addRunArtifact(port_tests);
    const test_step = b.step("test", "Run port unit tests");
    test_step.dependOn(&run_tests.step);
}
