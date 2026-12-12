module posix.sys.read;

version (Linux_Musl):
extern (C):
@system:
nothrow:
@nogc:

import posix.sys.types : ssize_t;
import errno : errno;

// read implementation for Linux_Musl
version (X86_64)
{
    ssize_t read(int fd, void* buf, size_t count)
    {
        ssize_t result;
        ulong fd_ul = cast(ulong)fd;
        ulong buf_ul = cast(ulong)buf;
        ulong count_ul = cast(ulong)count;
        asm @nogc nothrow
        {
            mov RAX, 0;          // read syscall number
            mov RDI, fd_ul;
            mov RSI, buf_ul;
            mov RDX, count_ul;
            syscall;
            mov result, RAX;
        }
        if (result < 0)
        {
            errno = cast(int)(-result);
            return -1;
        }
        return result;
    }
}
else version (AArch64)
{
    ssize_t read(int fd, void* buf, size_t count)
    {
        ssize_t result;
        ulong fd_ul = cast(ulong)fd;
        ulong buf_ul = cast(ulong)buf;
        ulong count_ul = cast(ulong)count;
        asm @nogc nothrow
        {
            "mov X8, 63; mov X0, %1; mov X1, %2; mov X2, %3; svc #0; mov %0, X0"
            : "=r"(result)
            : "r"(fd_ul), "r"(buf_ul), "r"(count_ul)
            : "x0", "x1", "x2", "x8", "memory";
        }
        if (result < 0)
        {
            errno = cast(int)(-result);
            return -1;
        }
        return result;
    }
}
