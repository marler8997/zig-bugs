# A dynamically linked program run from a memfd has no debug info for its stack traces

## Zig Version

```
0.17.1
```

`lib/std/debug/SelfInfo/Elf.zig` on master (5283aff726) is the same. Tested on x86_64-linux.

## Steps to Reproduce, Observed Behavior, and Expected Behavior

Save [repro.zig](repro.zig) and run:

```
zig run -lc repro.zig
```

It copies its executable into a memfd, runs it from there, and checks that the stack trace the child prints has source locations.

Observed: every frame in the executable is unknown, and it exits 1:

```
???:?:?: 0x11db75c in ??? (???)
???:?:?: 0x11c5e8e in ??? (???)
error: the stack trace has no source locations
```

It's the same in Debug and release modes. Without `-lc` (statically linked), the trace has source locations.

Expected:

```
repro.zig:7:36: 0x11db74c in printTrace (repro)
    std.debug.dumpCurrentStackTrace(.{});
                                   ^
```

## Cause

`dl_iterate_phdr` gives the main executable an empty name, so `Module.loadElf` opens the path from `std.process.executablePathAlloc`, which reads the `/proc/self/exe` link. For a program run from a memfd (or a deleted file) that's `/memfd:repro (deleted)`, which doesn't open, so the module has `error.MissingDebugInfo`. `/proc/self/exe` itself opens.

## Workaround

None short of patching std.

## Fix

`fix.patch` (relative to `lib/std`): on Linux, opens `/proc/self/exe` itself.

```
zig build repro-memfd-exe-stack-trace-no-debug-info   # succeeds if stock std has the bug
zig build fixed-memfd-exe-stack-trace-no-debug-info   # succeeds if fix.patch fixes it
```
