/*
 * butterlibc's own stdarg for -betterC -defaultlib= builds.
 *
 * The Makefile compiles with -defaultlib=, so druntime is not available and
 * "import stdarg;" would rely on the compiler's betterC remap to
 * core.stdc.stdarg. This module makes the dependency explicit instead.
 *
 * x86-64 SysV ABI: va_list is __va_list_tag[1]. The struct layout must match
 * the compiler's __builtin_va_list. va_start/va_end/va_copy are compiler
 * intrinsics (the function prologue must save the register arguments), but
 * they are declared here so no druntime module is involved; va_arg is
 * implemented below following the SysV rules (GP regs, then XMM regs for
 * floating point, then the overflow area on the stack).
 */

module butterlibc.stdarg;

version (X86_64):

struct __va_list_tag
{
    uint  gp_offset;         // bytes left in the GP register save area (max 48)
    uint  fp_offset;         // bytes left in the FP register save area (max 176)
    void* overflow_arg_area; // stack arguments, once registers are exhausted
    void* reg_save_area;     // where the prologue saved rdi..r9 and xmm0..7
}

alias va_list = __builtin_va_list;

pragma(LDC_va_start)
void va_start(T)(out va_list ap, ref T parmn) @nogc nothrow;

pragma(LDC_va_end)
void va_end(va_list ap) @nogc nothrow;

pragma(LDC_va_copy)
void va_copy(out va_list dest, va_list src) @nogc nothrow;

/// Retrieve the next variadic argument of type T.
/// pragma(inline, true): with -defaultlib= the compiler does not emit
/// template instantiations into importing objects, so force inlining.
pragma(inline, true)
T va_arg(T)(ref va_list ap) nothrow @nogc
{
    static if (is(T == float) || is(T == double) || is(T == real))
    {
        if (ap[0].fp_offset < 176) // 48 + 8 XMM regs * 16 bytes
        {
            auto p = cast(T*)(cast(size_t)ap[0].reg_save_area + ap[0].fp_offset);
            ap[0].fp_offset += 16;
            return *p;
        }
    }
    else
    {
        if (ap[0].gp_offset < 48) // 6 GP regs * 8 bytes
        {
            auto p = cast(T*)(cast(size_t)ap[0].reg_save_area + ap[0].gp_offset);
            ap[0].gp_offset += 8;
            return *p;
        }
    }
    // Overflow area: 8-byte aligned slots on the stack.
    auto p = cast(T*)ap[0].overflow_arg_area;
    ap[0].overflow_arg_area = cast(void*)(cast(size_t)p + ((T.sizeof + 7) & ~7UL));
    return *p;
}
