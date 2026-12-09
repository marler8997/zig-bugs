const std = @import("std");

pub fn main(init: std.process.Init.Minimal) !u8 {
    var args_buffer: [4096]u8 = undefined;
    var args_allocator: std.heap.FixedBufferAllocator = .init(&args_buffer);
    var args = try init.args.iterateAllocator(args_allocator.allocator());
    const exe = args.next().?;

    if (args.next() != null) {
        // the child process, spawned with no stderr
        const handle = std.os.windows.peb().ProcessParameters.hStdError;
        return switch (@typeInfo(@TypeOf(handle))) {
            .optional => if (handle == null) 0 else 3,
            // a non-optional pointer can't be null, but Windows gave us one
            else => if (@intFromPtr(handle) == 0) 1 else 3,
        };
    }

    var threaded: std.Io.Threaded = .init(std.heap.page_allocator, .{
        .environ = init.environ,
        .argv0 = .init(init.args),
    });
    const io = threaded.io();

    var child = try std.process.spawn(io, .{ .argv = &.{ exe, "child" }, .stderr = .close });
    const code = switch (try child.wait(io)) {
        .exited => |code| code,
        else => |term| std.debug.panic("child terminated with {any}", .{term}),
    };
    switch (code) {
        0 => {},
        1 => std.debug.print("bug: hStdError is null, but std types it as the non-optional HANDLE\n", .{}),
        else => std.debug.print("the child's hStdError wasn't null (exit code {d})\n", .{code}),
    }
    return code;
}
