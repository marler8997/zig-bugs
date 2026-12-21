# Mach-O linker resolves non-call references to an exported weak symbol to its stub

## Zig Version

```
0.17.1
```

Also present on 0.14.1, 0.15.2, 0.17.0 and master (0.18.0-dev.1926+f34eb1057). Tested by cross-compiling to x86_64-macos from x86_64 Windows.

## Steps to Reproduce, Observed Behavior, and Expected Behavior

[project/weak.s](project/weak.s) defines an exported weak function, calls it, and stores the address of a label inside it:

```asm
    .globl _weak_fn
    .weak_definition _weak_fn
_weak_fn:
    nop
Linside:
    retq

    .globl _main
_main:
    callq _weak_fn
    xorl %eax, %eax
    retq

    # the address of Linside, one byte into _weak_fn
    .section __DATA,__ptr
    .long Linside
```

Link it (the small page zero puts the program below 4GB, so the address fits in a `.long`):

```
cd project
zig build-exe weak.s -target x86_64-macos -lc -pagezero_size 0x1000
```

[repro.zig](repro.zig) links it with [project/build.zig](project/build.zig), reads the address back from the linked file and exits 1 if it's wrong. It doesn't run the program, so it works on any host (`zig build repro-macho-weak-symbol-data-reference-uses-stub`).

Observed: the stored address is one byte into `_weak_fn`'s stub:

```
__stubs is 0x2532-0x2538
_weak_fn+1 is 0x2529, the stored address is 0x2533
bug: the stored address isn't in _weak_fn
```

Expected: the stored address is `_weak_fn+1`.

An offset into a function means nothing in its stub, so whatever jumps there or reads from there goes wrong. It isn't specific to `.long` or to low addresses: `leaq Linside(%rip), %rax` in `_main`, with the default page zero, gets an address in `__stubs` too.

I hit this linking [wibo](https://github.com/decompals/wibo), which switches between 64-bit and 32-bit code with far jumps through addresses stored like this, in weak functions. The jumps landed in `__stubs`, in 32-bit mode, and the program crashed with SIGBUS. wibo's own release, linked by Apple's linker, has the right addresses.

## Cause

From reading `src/link/MachO` in 0.17.1:

- `Atom.scanRelocs` gives a symbol a stub if it's the target of a `.branch` relocation and is both exported and weak, since dyld can replace it with another image's definition.
- `Symbol.getAddress` returns the stub's address for any symbol that has one, unless it's called with `.stubs = false`. Relocations that aren't calls use it with the default, so once anything calls the symbol, they get the stub's address plus their offset.

With `.weak_definition` removed, or `.private_extern _weak_fn` added, the symbol gets no stub and the address is right.

## Workaround

Mark the symbol `.private_extern` (hidden visibility), if nothing outside the program needs it.

## Fix

No patch, since the bug is in the compiler rather than std. An untested idea: use the stub's address only for `.branch` relocations, or when the symbol is imported and has no other address.
