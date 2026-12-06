/*
 * Minimal TLS support for butterlibc (Linux x86_64 and aarch64, musl ABI,
 * initial thread).
 *
 * x86_64 musl: the static TLS block sits immediately below the thread
 * pointer; a variable at template offset o lives at TP - align_up(memsz,
 * align) + o, accessed as %fs:negative_offset (local-exec).
 * aarch64 musl: the TCB (musl's struct pthread) ends at the thread pointer
 * with dtv at TP-8; the TLS block sits above TP after a gap, so a variable
 * at template offset o lives at TP + align_up(16, align) + o, accessed as
 * tpidr_el0:positive_offset (local-exec).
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
    PT_TLS         = 7,
    ARCH_SET_FS    = 0x1002,
    ARCH_GET_FS    = 0x1003,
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

/// TCB size and field offsets from the thread pointer, per musl ABI.
/// x86_64: TCB at TP, self at TP+0, dtv at TP+8; TLS block below TP.
/// aarch64: struct pthread ends at TP, self at TP-16, dtv at TP-8;
/// TLS block above TP.
enum TCB_SIZE = 16;
version (X86_64)
{
    enum long SELF_OFFSET = 0;
    enum long DTV_OFFSET  = 8;
}
else version (AArch64)
{
    enum long SELF_OFFSET = -16;
    enum long DTV_OFFSET  = -8;
}

/// tls_index as passed to __tls_get_addr (musl's size_t[2]).
struct tls_index
{
    size_t ti_module;
    size_t ti_offset;
}

/// Static storage for the initial thread's TLS block and TCB.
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

/// True if a loader already installed a thread pointer. Must not read
/// %fs:0 on x86_64 to test this: that read faults while the FS base is
/// still 0 (static executable), so query the base via ARCH_GET_FS instead.
private bool thread_pointer_installed() nothrow @nogc
{
    version (X86_64)
    {
        ulong fs_base = 0;
        raw_syscall3(SYS_arch_prctl, ARCH_GET_FS, cast(long)&fs_base);
        return fs_base != 0;
    }
    else version (AArch64)
    {
        return thread_pointer() !is null; // reading tpidr_el0 cannot fault
    }
    else
    {
        return false;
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
    auto tcb_base = cast(ubyte*)tp + SELF_OFFSET;
    *cast(void**)tcb_base = cast(void*)tcb_base;
    *cast(void***)(cast(ubyte*)tp + DTV_OFFSET) = cast(void**)dtv_storage.ptr;
    version (X86_64)
        raw_syscall3(SYS_arch_prctl, ARCH_SET_FS, cast(long)tp); // %fs = tp
    else version (AArch64)
    {
        import ldc.llvmasm;
        __asm!(void)("msr tpidr_el0, $0", "r", tp); // TP = tp, no syscall needed
    }
}

/// Called from _start with the initial stack pointer and argc. argc is
/// passed separately because the call itself may overwrite sp[0]: when
/// the loader is invoked directly it may hand off a stack that is not
/// 16-byte aligned, and crt0's call then pushes the return address onto
/// the argc slot.
void __init_tls(const ulong* sp, ulong argc) nothrow @nogc
{
    size_t base = cast(size_t)tls_area.ptr;

    // Walk the initial stack: argc, argv..., NULL, envp..., NULL, auxv...
    const(ulong)* p = sp !is null ? sp + 1 + argc + 1 : null;
    if (p !is null)
    {
        while (*p != 0)
            p++;
        p++; // p now at auxv
    }

    ulong phdr = 0, phnum = 0;
    if (p !is null)
    {
        for (; p[0] != 0; p += 2)
        {
            if (p[0] == AT_PHDR)
                phdr = p[1];
            else if (p[0] == AT_PHNUM)
                phnum = p[1];
        }
    }

    // A dynamic loader (PT_INTERP, or invoked directly as in
    // /lib/ld-musl-x86_64.so.1 ./prog) runs before _start and already
    // installed a thread pointer whose DTV covers every loaded module,
    // including libbutterc.so's own TLS. Do not clobber it. Direct loader
    // invocation leaves AT_BASE=0, so detect an installed thread pointer
    // itself instead of relying on AT_BASE.
    if (thread_pointer_installed())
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

    // Fallback TP when there is no usable TLS template. On aarch64 the TCB
    // lives in the TCB_SIZE bytes below TP, so TP must be TCB_SIZE into
    // tls_area to keep the TCB writes inside it.
    version (AArch64)
        immutable fb_tp = base + TCB_SIZE;
    else
        immutable fb_tp = base;

    if (tls_ph is null || tls_ph.p_align == 0 || tls_ph.p_align > 16)
    {
        install_tp(fb_tp, base); // no usable TLS template; thread pointer still valid
        return;
    }

    immutable memsz  = cast(size_t)tls_ph.p_memsz;
    immutable talign = cast(size_t)tls_ph.p_align;
    immutable s = (memsz + talign - 1) & ~(talign - 1); // aligned block size
    version (AArch64)
        immutable gap = (TCB_SIZE + talign - 1) & ~(talign - 1); // gap above TP
    else
        immutable gap = 0;
    if (tls_ph.p_filesz > memsz || s + TCB_SIZE + gap > tls_area.length)
    {
        install_tp(fb_tp, base);
        return;
    }

    // Copy the initialized TLS template, then place the TCB relative to it.
    // x86_64 musl: TLS block below TP -> block at base, TP = base + s,
    //              TCB at TP (above the block).
    // aarch64 musl: TCB in the TCB_SIZE bytes below TP -> TP = base + TCB_SIZE,
    //               TLS block above TP after the alignment gap.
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
        immutable tp = base + TCB_SIZE;
        auto dst = cast(ubyte*)(tp + gap);
        auto src = cast(const(ubyte)*)tls_ph.p_vaddr;
        foreach (i; 0 .. cast(size_t)tls_ph.p_filesz)
            dst[i] = src[i];
        install_tp(tp, tp + gap);
    }
}

/// musl ABI: returns dtv[ti_module] + ti_offset. Only module 1 is supported.
void* __tls_get_addr(tls_index* ti) nothrow @nogc
{
    if (ti is null)
        return null;
    auto tp = thread_pointer();
    if (tp is null)
        return null;
    // The DTV location is architecture-specific: TP+8 on x86_64 musl,
    // TP-8 on aarch64 musl (loader-installed TCB sits below TP).
    auto dtv = *cast(void***)(cast(ubyte*)tp + DTV_OFFSET);
    if (dtv is null)
        return null;
    if (ti.ti_module == 0 || ti.ti_module > cast(size_t)dtv[0])
        return null;
    return cast(void*)(cast(size_t)dtv[ti.ti_module] + ti.ti_offset);
}
