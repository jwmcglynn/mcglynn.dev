const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const root_module = b.createModule(.{
        .root_source_file = b.path("sitegen/main.zig"),
        .target = target,
        .optimize = optimize,
    });

    const exe = b.addExecutable(.{
        .name = "sitegen",
        .root_module = root_module,
    });
    b.installArtifact(exe);

    const run = b.addRunArtifact(exe);
    run.addArg("build");

    const site_step = b.step("site", "Generate the static site in build/");
    site_step.dependOn(&run.step);

    const serve = b.addRunArtifact(exe);
    serve.addArgs(&.{ "serve", "build" });
    if (b.args) |args| serve.addArgs(args);
    serve.step.dependOn(&run.step);

    const serve_step = b.step("serve", "Generate and serve the site on http://127.0.0.1:8000");
    serve_step.dependOn(&serve.step);

    const tests = b.addTest(.{ .root_module = root_module });
    const run_tests = b.addRunArtifact(tests);
    const test_step = b.step("test", "Run generator and Markdown parser tests");
    test_step.dependOn(&run_tests.step);
}
