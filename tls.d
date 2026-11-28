/*
 * Minimal TLS support for butterlibc (x86_64 Linux, musl ABI, initial thread).
 *
 * musl places the static TLS block immediately below the thread pointer:
 * a variable at template offset o lives at TP - align_up(p_memsz, p_align) + o.
 * The compiler accesses it directly as %fs:negative_offset (local-exec),
 * so all the runtime must do is:
 *   1. find the program's PT_TLS via the auxiliary vector,
 *   2. copy the TLS template into a static buffer,
 *   3. point %fs just above the buffer (arch_prctl ARCH_SET_FS).
 *
 * Not supported yet (fine for local-exec): DTV/__tls_get_addr (dynamic
 * TLS models), PIE load base (link tests with -no-pie), threads.
 */

module tls;

version (Linux_Musl):

extern (C):

enum : long
{
    AT_PHDR        = 3,
    AT_PHNUM       = 5,
    PT_TLS         = 7,
    ARCH_SET_FS    = 0x1002,
    SYS_arch_prctl = 158, // x86_64
}

struct elf64_phdr
{
    uint  p_type;
    uint  p_flags;
    ulong p_offset;
    ulong p_vaddr;
    ulong p_paddr;
    ulong p_filesz;
    ulong p_memsz;
    ulong p_align;
}

/// Static storage for the initial thread's TLS block.
private align(16) __gshared ubyte[4096] tls_area;

private long raw_syscall3(long n, long a, long b) nothrow @nogc
{
    version (X86_64)
    {
        long ret;
        asm nothrow @nogc
        {
            mov RAX, n;
            mov RDI, a;
            mov RSI, b;
            syscall;
            mov ret, RAX;
        }
        return ret;
    }
    else
    {
        return -1;
    }
}

/// Called from _start with the initial stack pointer (argc at sp[0]).
void __init_tls(const ulong* sp) nothrow @nogc
{
    // %fs must be valid even for programs without TLS, so always install it.
    size_t tp = cast(size_t)tls_area.ptr;

    if (sp is null)
    {
        raw_syscall3(SYS_arch_prctl, ARCH_SET_FS, cast(long)tp);
        return;
    }

    // Walk the initial stack: argc, argv..., NULL, envp..., NULL, auxv...
    const(ulong)* p = sp + 1 + sp[0] + 1;
    while (*p != 0)
        p++;
    p++; // p now at auxv

    ulong phdr = 0, phnum = 0;
    for (; p[0] != 0; p += 2)
    {
        if (p[0] == AT_PHDR)
            phdr = p[1];
        else if (p[0] == AT_PHNUM)
            phnum = p[1];
    }
    if (phdr == 0 || phnum == 0)
    {
        raw_syscall3(SYS_arch_prctl, ARCH_SET_FS, cast(long)tp);
        return;
    }

    // Find PT_TLS in the program headers.
    auto ph = cast(const(elf64_phdr)*)phdr;
    const(elf64_phdr)* tls_ph = null;
    foreach (i; 0 .. phnum)
    {
        if (ph[i].p_type == PT_TLS)
        {
            tls_ph = &ph[i];
            break;
        }
    }
    if (tls_ph is null || tls_ph.p_align == 0 || tls_ph.p_align > 16)
    {
        raw_syscall3(SYS_arch_prctl, ARCH_SET_FS, cast(long)tp);
        return;
    }

    immutable memsz  = cast(size_t)tls_ph.p_memsz;
    immutable talign = cast(size_t)tls_ph.p_align;
    immutable s = (memsz + talign - 1) & ~(talign - 1); // aligned block size
    if (tls_ph.p_filesz > memsz || s > tls_area.length)
    {
        raw_syscall3(SYS_arch_prctl, ARCH_SET_FS, cast(long)tp);
        return;
    }

    // Copy the initialized TLS template; TCB/TP sits right above the block.
    auto dst = cast(ubyte*)tp;
    auto src = cast(const(ubyte)*)tls_ph.p_vaddr; // non-PIE: vaddr is absolute
    foreach (i; 0 .. cast(size_t)tls_ph.p_filesz)
        dst[i] = src[i];
    tp += s;

    raw_syscall3(SYS_arch_prctl, ARCH_SET_FS, cast(long)tp);
}
