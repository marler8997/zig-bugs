# Windows: the PEB's `hStdInput`, `hStdOutput` and `hStdError` are typed as non-optional `HANDLE`, but Windows leaves them null

## Zig Version

```
0.17.1
```

Also reproduced on `0.17.0`. Tested on x86_64-windows.

## Steps to Reproduce, Observed Behavior, and Expected Behavior

Save [repro.zig](repro.zig) and run:

```
zig run repro.zig
```

It spawns itself with `.stderr = .close`, and the child reads `std.os.windows.peb().ProcessParameters.hStdError`.

Observed: the field is null, even though its type is the non-optional `HANDLE`. The program exits 1:

```
bug: hStdError is null, but std types it as the non-optional HANDLE
```

Expected: the fields are `?HANDLE`, so code can check for a missing handle and set one to null.

Windows leaves these fields null whenever a process has no standard handles, for example:

- a GUI subsystem program launched from Explorer or a shortcut
- a console subsystem program with the [`detached` console allocation policy](https://learn.microsoft.com/en-us/windows/console/console-allocation-policy) launched from Explorer
- a child process spawned with `STARTF_USESTDHANDLES` and null handles, which is what `std.process.spawn` does for `.close`

The documented API agrees: [`GetStdHandle`](https://learn.microsoft.com/en-us/windows/console/getstdhandle) returns NULL "if an application does not have associated standard handles". The STARTUPINFOW struct in the same file already declares its `hStdInput`, `hStdOutput` and `hStdError` as `?HANDLE`.

## Cause

`RTL_USER_PROCESS_PARAMETERS` in `lib/std/os/windows.zig` declares:

```zig
hStdInput: HANDLE,
hStdOutput: HANDLE,
hStdError: HANDLE,
```

A null in a non-optional pointer is illegal behavior. Code can't compare it with `null` or assign `null` to it.

## Workaround

Reinterpret the three fields as optional, for example:

```zig
const params = std.os.windows.peb().ProcessParameters;
const std_handles: *extern struct { in: ?HANDLE, out: ?HANDLE, err: ?HANDLE } = @ptrCast(&params.hStdInput);
```

## Fix

[fix.patch](fix.patch) makes the fields `?HANDLE`. `std.Io.File.stdin`, `stdout` and `stderr` need a non-optional handle, so they use `INVALID_HANDLE_VALUE` when the field is null. That keeps today's behavior: writing to stderr when there's no stderr quietly fails, as it does with a null handle now (checked with `std.debug.print`, `std.log` and a `File.stderr()` writer in Debug and ReleaseSafe).

Whether `File` should be able to say that there's no handle at all is a separate question.

```
zig build repro-windows-peb-std-handles-not-optional   # succeeds if stock std has the bug
zig build fixed-windows-peb-std-handles-not-optional   # succeeds if fix.patch fixes it
```
