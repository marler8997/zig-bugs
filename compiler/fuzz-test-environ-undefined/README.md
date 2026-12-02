# `std.testing.environ` is undefined in a fuzz test run with `--fuzz`

## Zig Version

```
0.17.1
```

The fuzz path of `lib/compiler/test_runner.zig` on master (5283aff726) is the same. Tested on x86_64-linux.

## Steps to Reproduce, Observed Behavior, and Expected Behavior

[project/test.zig](project/test.zig) has a fuzz test that fails if `std.testing.environ` has no `PATH`:

```zig
fn testOne(_: void, smith: *std.testing.Smith) anyerror!void {
    _ = smith.value(u8);
    if (std.testing.environ.getPosix("PATH") == null) return error.NoPath;
}
```

Fuzz it:

```
cd project
zig build test --fuzz=10
```

[repro.zig](repro.zig) does the same and exits 1 if the test failed (`zig build repro-fuzz-test-environ-undefined`).

Observed: `zig build test` without `--fuzz` passes, but with `--fuzz` the test fails:

```
failed with error.NoPath
error: test 'test.test.fuzz' exited with code 1; input saved to '.zig-cache/f/crash'
```

Other uses of the undefined `Environ` crash instead, e.g. a general protection exception in `Environ.getPosix`.

Expected: `std.testing.environ` holds the process environment in a fuzz test, as it does in a test run without `--fuzz`.

## Cause

`runner_test_run`, which runs a test in the fuzzer, sets `testing.io_instance` with the process environment but never sets `testing.environ`, which the other paths of the test runner set (`testing.environ = init.environ;`).

## Workaround

A custom test runner with the fix below, through `addTest`'s `test_runner` option.

## Fix

In `lib/compiler/test_runner.zig`:

```diff
@@ -442,6 +442,7 @@ var fuzz_runner: if (builtin.fuzz) struct {
         defer if (testing.allocator_instance.deinit() != 0) std.process.exit(1);
         is_fuzz_test = false;
 
+        testing.environ = fuzz_runner.threaded_io.environ.process_environ;
         testing.io_instance = .init(testing.allocator, .{
             .argv0 = fuzz_runner.threaded_io.argv0,
             .environ = fuzz_runner.threaded_io.environ.process_environ,
```
