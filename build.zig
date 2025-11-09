const std = @import("std");
const raylib_zig = @import("raylib_zig");

pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // Add raylib-zig dependency
    const raylib_dep = b.dependency("raylib_zig", .{
        .target = target,
        .optimize = optimize,
    });

    const raylib = raylib_dep.module("raylib");
    const raylib_artifact = raylib_dep.artifact("raylib");

    // Add zig-cli dependency
    const cli_dep = b.dependency("cli", .{
        .target = target,
        .optimize = optimize,
    });
    const cli = cli_dep.module("cli");

    // Native build
    const exe = b.addExecutable(.{
        .name = "ziginit",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "raylib", .module = raylib },
                .{ .name = "cli", .module = cli },
            },
        }),
    });

    exe.linkLibrary(raylib_artifact);
    b.installArtifact(exe);

    // Install templates.json and templates directory alongside the executable
    const install_templates_json = b.addInstallFile(b.path("templates.json"), "bin/templates.json");
    b.getInstallStep().dependOn(&install_templates_json.step);

    const install_templates_dir = b.addInstallDirectory(.{
        .source_dir = b.path("templates"),
        .install_dir = .bin,
        .install_subdir = "templates",
    });
    b.getInstallStep().dependOn(&install_templates_dir.step);

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    const run_step = b.step("run", "Run the app");
    run_step.dependOn(&run_cmd.step);
}
