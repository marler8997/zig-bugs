    .text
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

    .subsections_via_symbols
