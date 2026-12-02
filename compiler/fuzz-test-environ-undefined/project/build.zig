const std = @import("std");

pub fn build(b: *std.Build) void {
    const test_exe = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("test.zig"),
            .target = b.graph.host,
        }),
        // the fuzzer's instrumentation needs LLVM, which 0.17 doesn't pick by itself
        .use_llvm = true,
    });
    b.step("test", "Run the fuzz test").dependOn(&b.addRunArtifact(test_exe).step);
}
