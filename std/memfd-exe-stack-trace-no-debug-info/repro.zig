//! Runs itself from a memfd and checks that the stack trace it prints there
//! has source locations.
const std = @import("std");
const linux = std.os.linux;

noinline fn printTrace() void {
    std.debug.dumpCurrentStackTrace(.{});
}

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    if (args.len > 1) return printTrace();
    const exe = try std.Io.Dir.cwd().readFileAlloc(init.io, "/proc/self/exe", arena, .unlimited);
    const rc = linux.memfd_create("repro", 0);
    switch (linux.errno(rc)) {
        .SUCCESS => {},
        else => |e| std.debug.panic("memfd_create failed, errno {d}", .{@backingInt(e)}),
    }
    const memfd: std.Io.File = .{ .handle = @intCast(rc), .flags = .{ .nonblocking = false } };
    try memfd.writeStreamingAll(init.io, exe);
    const result = try std.process.run(arena, init.io, .{
        .argv = &.{ try std.fmt.allocPrint(arena, "/proc/self/fd/{d}", .{memfd.handle}), "child" },
    });
    try std.Io.File.stderr().writeStreamingAll(init.io, result.stderr);
    if (std.mem.indexOf(u8, result.stderr, "repro.zig:") == null) {
        std.log.err("the stack trace has no source locations", .{});
        std.process.exit(1);
    }
}
