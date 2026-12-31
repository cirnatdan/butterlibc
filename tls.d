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
 * Not supported yet: PIE load base (link tests with -no-pie), threads, and
 * modules beyond the executable in the self-initialized path (with a loader,
 * the loader's DTV covers every loaded module).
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

/// Environment pointer array: envp on the initial stack, i.e. argv[argc+1]
/// onwards. Assigned by __init_tls (called from _start with the initial
/// stack pointer) before main runs; null if there is no initial stack.
/// Programs must start via butterlibc's _start so __init_tls runs — a foreign
/// crt0 loading libbutterc.so leaves this null and getenv() returns null.
__gshared char** environ;

/// argv[0] from the initial stack (sp[1] when argc > 0), assigned by
/// __init_tls alongside environ before main runs; null if there is no
/// initial stack. Read by getprogname() (stdlib/progname.d) to derive the
/// default program name for the err/warn family (stdlib/err.d).
__gshared const(char)* __argv0;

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

/// Write msg to stderr and exit(127). Used when a present PT_TLS template
/// cannot be installed: continuing would let local-exec accesses read
/// outside tls_area.
private void fatal(const(char)[] msg) nothrow @nogc
{
    auto p = msg.ptr;
    auto len = msg.length;
    version (X86_64)
    {
        asm nothrow @nogc
        {
            mov RAX, 1;          // SYS_write
            mov RDI, 2;          // stderr
            mov RSI, p;
            mov RDX, len;
            syscall;
            mov RAX, 60;         // SYS_exit
            mov RDI, 127;
            syscall;
        }
    }
    else version (AArch64)
    {
        import ldc.llvmasm;
        __asm!(void)("mov x8, #64\n mov x0, #2\n mov x1, $0\n mov x2, $1\n svc #0\n"
                     ~ "mov x8, #93\n mov x0, #127\n svc #0\n",
                     "r,r,~{x0},~{x1},~{x2},~{x8}", p, len);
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
    environ = cast(char**)p;
    // argv[0] sits at sp[1] (sp[0] is argc); remember it for getprogname()
    // (stdlib/progname.d) before main runs.
    __argv0 = (sp !is null && argc > 0) ? cast(const(char)*)sp[1] : null;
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

    // No PT_TLS: the program has no thread-locals, but install a valid TCB
    // anyway so %fs:0/tpidr_el0 reads are safe. On aarch64 the TCB lives in
    // the TCB_SIZE bytes below TP, so TP must be TCB_SIZE into tls_area to
    // keep the TCB writes inside it.
    if (tls_ph is null)
    {
        version (AArch64)
            install_tp(base + TCB_SIZE, base);
        else
            install_tp(base, base);
        return;
    }

    // A present but uninstallable template must not be ignored: local-exec
    // accesses would then read outside tls_area. Stop startup instead.
    immutable memsz  = cast(size_t)tls_ph.p_memsz;
    immutable talign = cast(size_t)tls_ph.p_align;
    if (talign == 0 || (talign & (talign - 1)) != 0 || talign > 4096
        || tls_ph.p_filesz > memsz)
        fatal("butterlibc: unusable PT_TLS template\n");

    immutable s = (memsz + talign - 1) & ~(talign - 1); // aligned block size

    // Copy the initialized TLS template, then place the TCB relative to it.
    // x86_64 musl: TLS block below TP -> block at a talign-aligned address,
    //              TP = block + s, TCB at TP (above the block).
    // aarch64 musl: TCB in the TCB_SIZE bytes below TP, TLS block at
    //               TP + align_up(TCB_SIZE, p_align), p_align-aligned.
    version (X86_64)
    {
        immutable block = (base + talign - 1) & ~(talign - 1);
        if (block - base + s + TCB_SIZE > tls_area.length)
            fatal("butterlibc: PT_TLS template too large for tls_area\n");
        auto dst = cast(ubyte*)block;
        auto src = cast(const(ubyte)*)tls_ph.p_vaddr; // non-PIE: vaddr is absolute
        foreach (i; 0 .. cast(size_t)tls_ph.p_filesz)
            dst[i] = src[i];
        install_tp(block + s, block);
    }
    else version (AArch64)
    {
        // ABI gap above TP is align_up(TCB_SIZE, p_align); the block sits at
        // TP + gap and must itself be p_align-aligned, so align TP first.
        immutable tp = (base + TCB_SIZE + talign - 1) & ~(talign - 1);
        immutable block = tp + ((TCB_SIZE + talign - 1) & ~(talign - 1));
        if (block - base + s > tls_area.length)
            fatal("butterlibc: PT_TLS template too large for tls_area\n");
        auto dst = cast(ubyte*)block;
        auto src = cast(const(ubyte)*)tls_ph.p_vaddr;
        foreach (i; 0 .. cast(size_t)tls_ph.p_filesz)
            dst[i] = src[i];
        install_tp(tp, block);
    }
}

/// musl ABI: returns dtv[ti_module] + ti_offset. With a loader-installed
/// DTV every loaded module is covered; the self-initialized path only has
/// module 1 (the executable).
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
