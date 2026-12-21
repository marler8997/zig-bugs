const std = @import("std");

pub fn build(b: *std.Build) void {
    const exe = b.addExecutable(.{
        .name = "weak",
        .root_module = b.createModule(.{
            .target = b.resolveTargetQuery(.{ .cpu_arch = .x86_64, .os_tag = .macos }),
            .link_libc = true,
        }),
    });
    exe.root_module.addAssemblyFile(b.path("weak.s"));
    // below 4GB, so the address fits in a .long
    exe.pagezero_size = 0x1000;
    b.installArtifact(exe);
}
