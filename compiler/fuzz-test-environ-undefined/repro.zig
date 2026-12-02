//! Fuzzes project/test.zig, whose test fails if std.testing.environ has no
//! PATH, and exits 1 if it failed.
//!   zig run repro.zig -- ZIG project/build.zig CACHE_DIR PREFIX
const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    if (args.len != 5) {
        std.log.err("usage: repro ZIG BUILD_ZIG CACHE_DIR PREFIX", .{});
        std.process.exit(2);
    }
    const result = try std.process.run(arena, init.io, .{ .argv = &.{
        args[1],        "build", "test",        "--fuzz=10",
        "--build-file", args[2], "--cache-dir", args[3],
        "--prefix",     args[4],
    } });
    try std.Io.File.stderr().writeStreamingAll(init.io, result.stderr);
    // --fuzz=N exits 0 even when the test fails (#37167), so check its output
    if (std.mem.indexOf(u8, result.stderr, "input saved to") != null) {
        std.log.err("the fuzz test failed", .{});
        std.process.exit(1);
    }
}
