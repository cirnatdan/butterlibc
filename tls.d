/*
 * Minimal TLS support for butterlibc (Linux x86_64 and aarch64, musl ABI,
 * initial thread).
 *
 * x86_64 musl: the static TLS block sits immediately below the thread
 * pointer; a variable at template offset o lives at TP - align_up(memsz,
 * align) + o, accessed as %fs:negative_offset (local-exec).
 * aarch64 musl: the TLS block sits above the TCB; the variable lives at
 * TP + sizeof(tcb) + o, accessed as tpidr_el0:positive_offset.
 * Either way the runtime must:
 *   1. find the program's PT_TLS via the auxiliary vector,
 *   2. copy the TLS template into a static buffer,
 *   3. point the thread pointer at the TCB (arch_prctl ARCH_SET_FS on
 *      x86_64, msr tpidr_el0 on aarch64).
 *
 * __tls_get_addr (musl ABI: dtv[module] + offset) exists because D-level
 * thread-locals in the shared library (e.g. errno) reference it.
 *
 * Not supported yet: PIE load base (link tests with -no-pie), modules
 * beyond the executable, threads.
 */

module tls;

version (Linux_Musl):

extern (C):

enum : long
{
    AT_PHDR        = 3,
    AT_PHNUM       = 5,
    AT_BASE        = 7, // interpreter (dynamic loader) base, 0 if none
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

/// Minimal TCB (musl struct pthread prefix): self at 0, dtv at 8.
struct tcb
{
    void*  self;
    void** dtv;
}

/// tls_index as passed to __tls_get_addr (musl's size_t[2]).
struct tls_index
{
    size_t ti_module;
    size_t ti_offset;
}

/// Static storage for the initial thread's TLS block, TCB above it.
private align(16) __gshared ubyte[65536] tls_area; // .bss, so this costs no file size

/// DTV: [0] = generation, [1] = module 1 (the executable) TLS block.
private __gshared void*[16] dtv_storage;

private void* thread_pointer() nothrow @nogc
{
    version (X86_64)
    {
        void* tp;
        asm nothrow @nogc
        {
            mov RAX, FS:0;
            mov tp, RAX;
        }
        return tp;
    }
    else version (AArch64)
    {
        import ldc.llvmasm;
        return __asm!(void*)("mrs $0, tpidr_el0", "=r");
    }
    else
    {
        return null;
    }
}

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

/// Fill the TCB at tp and install it as the thread pointer.
private void install_tp(size_t tp, size_t block_base) nothrow @nogc
{
    dtv_storage[0] = cast(void*)1;      // generation
    dtv_storage[1] = cast(void*)block_base;
    auto tcbp = cast(tcb*)tp;
    tcbp.self = tcbp;
    tcbp.dtv = cast(void**)dtv_storage.ptr;
    version (X86_64)
        raw_syscall3(SYS_arch_prctl, ARCH_SET_FS, cast(long)tp); // %fs = tp
    else version (AArch64)
    {
        import ldc.llvmasm;
        __asm!(void)("msr tpidr_el0, $0", "r", tp); // TP = tp, no syscall needed
    }
}

/// Called from _start with the initial stack pointer (argc at sp[0]).
void __init_tls(const ulong* sp) nothrow @nogc
{
    size_t base = cast(size_t)tls_area.ptr;

    // Walk the initial stack: argc, argv..., NULL, envp..., NULL, auxv...
    const(ulong)* p = sp !is null ? sp + 1 + sp[0] + 1 : null;
    if (p !is null)
    {
        while (*p != 0)
            p++;
        p++; // p now at auxv
    }

    ulong phdr = 0, phnum = 0, at_base = 0;
    if (p !is null)
    {
        for (; p[0] != 0; p += 2)
        {
            if (p[0] == AT_PHDR)
                phdr = p[1];
            else if (p[0] == AT_PHNUM)
                phnum = p[1];
            else if (p[0] == AT_BASE)
                at_base = p[1];
        }
    }

    // A dynamic loader (e.g. musl ld.so as PT_INTERPRET) runs before _start
    // and already installed a thread pointer whose DTV covers every loaded
    // module, including libbutterc.so's own TLS. Do not clobber it.
    // Detect via AT_BASE (interpreter base, 0 for static binaries).
    // Note: direct loader invocation (/lib/ld-musl-x86_64.so.1 ./prog)
    // leaves AT_BASE=0; that case is not supported yet.
    if (at_base != 0)
        return;

    // Find PT_TLS in the program headers.
    const(elf64_phdr)* tls_ph = null;
    if (phdr != 0 && phnum != 0)
    {
        auto ph = cast(const(elf64_phdr)*)phdr;
        foreach (i; 0 .. phnum)
        {
            if (ph[i].p_type == PT_TLS)
            {
                tls_ph = &ph[i];
                break;
            }
        }
    }

    if (tls_ph is null || tls_ph.p_align == 0 || tls_ph.p_align > 16)
    {
        install_tp(base, base); // no usable TLS template; %fs still valid
        return;
    }

    immutable memsz  = cast(size_t)tls_ph.p_memsz;
    immutable talign = cast(size_t)tls_ph.p_align;
    immutable s = (memsz + talign - 1) & ~(talign - 1); // aligned block size
    if (tls_ph.p_filesz > memsz || s + tcb.sizeof + talign > tls_area.length)
    {
        install_tp(base, base);
        return;
    }

    // Copy the initialized TLS template, then place the TCB relative to it.
    // x86_64 musl: TLS block below TP  -> block at base,      TP = base + s.
    // aarch64 musl: TLS block above TP -> TCB at base, block at base + tcb.
    version (X86_64)
    {
        auto dst = cast(ubyte*)base;
        auto src = cast(const(ubyte)*)tls_ph.p_vaddr; // non-PIE: vaddr is absolute
        foreach (i; 0 .. cast(size_t)tls_ph.p_filesz)
            dst[i] = src[i];
        install_tp(base + s, base);
    }
    else version (AArch64)
    {
        immutable block = (base + tcb.sizeof + talign - 1) & ~(talign - 1);
        auto dst = cast(ubyte*)block;
        auto src = cast(const(ubyte)*)tls_ph.p_vaddr;
        foreach (i; 0 .. cast(size_t)tls_ph.p_filesz)
            dst[i] = src[i];
        install_tp(base, block);
    }
}

/// musl ABI: returns dtv[ti_module] + ti_offset. Only module 1 is supported.
void* __tls_get_addr(tls_index* ti) nothrow @nogc
{
    if (ti is null)
        return null;
    auto tcbp = cast(const(tcb)*)thread_pointer();
    if (tcbp is null || tcbp.dtv is null)
        return null;
    if (ti.ti_module == 0 || ti.ti_module > cast(size_t)tcbp.dtv[0])
        return null;
    return cast(void*)(cast(size_t)tcbp.dtv[ti.ti_module] + ti.ti_offset);
}
