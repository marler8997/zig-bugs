//! Links project/weak.s for x86_64-macos and exits 1 if the address it stores
//! in __DATA,__ptr isn't the one it asked for, one byte into _weak_fn. Only
//! reads the linked file, so it runs on any host.
//!   zig run repro.zig -- ZIG project/build.zig CACHE_DIR PREFIX
const std = @import("std");
const macho = std.macho;

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    if (args.len != 5) {
        std.log.err("usage: repro ZIG BUILD_ZIG CACHE_DIR PREFIX", .{});
        std.process.exit(2);
    }
    const result = try std.process.run(arena, init.io, .{ .argv = &.{
        args[1],        "build",
        "--build-file", args[2],
        "--cache-dir",  args[3],
        "--prefix",     args[4],
    } });
    if (!std.meta.eql(result.term, .{ .exited = 0 })) {
        std.log.err("zig build failed:\n{s}", .{result.stderr});
        std.process.exit(2);
    }

    const path = try std.fs.path.join(arena, &.{ args[4], "bin", "weak" });
    const data = try std.Io.Dir.cwd().readFileAlloc(init.io, path, arena, .unlimited);
    var pointer: ?u32 = null;
    var stubs: ?macho.section_64 = null;
    var weak_fn: ?u64 = null;

    const header = read(macho.mach_header_64, data, 0);
    var offset: usize = @sizeOf(macho.mach_header_64);
    for (0..header.ncmds) |_| {
        const lc = read(macho.load_command, data, offset);
        switch (lc.cmd) {
            .SEGMENT_64 => for (0..read(macho.segment_command_64, data, offset).nsects) |i| {
                const sect = read(macho.section_64, data, offset + @sizeOf(macho.segment_command_64) + i * @sizeOf(macho.section_64));
                if (std.mem.eql(u8, sect.sectName(), "__ptr")) pointer = read(u32, data, sect.offset);
                if (std.mem.eql(u8, sect.sectName(), "__stubs")) stubs = sect;
            },
            .SYMTAB => {
                const symtab = read(macho.symtab_command, data, offset);
                for (0..symtab.nsyms) |i| {
                    const sym = read(macho.nlist_64, data, symtab.symoff + i * @sizeOf(macho.nlist_64));
                    const name = std.mem.sliceTo(data[symtab.stroff + sym.n_strx ..], 0);
                    if (std.mem.eql(u8, name, "_weak_fn")) weak_fn = sym.n_value;
                }
            },
            else => {},
        }
        offset += lc.cmdsize;
    }

    const expected = weak_fn.? + 1;
    if (stubs) |s| std.debug.print("__stubs is 0x{x}-0x{x}\n", .{ s.addr, s.addr + s.size });
    std.debug.print("_weak_fn+1 is 0x{x}, the stored address is 0x{x}\n", .{ expected, pointer.? });
    if (pointer.? != expected) {
        std.debug.print("bug: the stored address isn't in _weak_fn\n", .{});
        std.process.exit(1);
    }
}

fn read(comptime T: type, data: []const u8, offset: usize) T {
    return std.mem.bytesToValue(T, data[offset..][0..@sizeOf(T)]);
}
