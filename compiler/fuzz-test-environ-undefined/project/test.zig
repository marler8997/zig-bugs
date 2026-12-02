const std = @import("std");

test "fuzz" {
    try std.testing.fuzz({}, testOne, .{});
}

fn testOne(_: void, smith: *std.testing.Smith) anyerror!void {
    _ = smith.value(u8);
    if (std.testing.environ.getPosix("PATH") == null) return error.NoPath;
}
