module posix.sys.open;

version (Linux_Musl):
extern (C):
@system:
nothrow:
@nogc:

import errno : errno;
import sys.linux.syscalls;

// open implementation for Linux_Musl
int open(const char* path, int flags, ...)
{
	int result;
	version (X86_64)
	{
		int mode = 0;
		if (flags & 0x40) { // O_CREAT
			import stdarg : va_list, va_start, va_arg, va_end;
			va_list args;
			va_start(args, flags);
			mode = va_arg!int(args);
			va_end(args);
		}
		long r = syscall(SYS.open, cast(long)path, cast(long)flags, cast(long)mode);
		result = cast(int)r;
	}
	else version (AArch64)
	{
		// AArch64 has no open(2), only openat(2); AT_FDCWD = -100
		int mode = 0;
		if (flags & 0x40) { // O_CREAT
			import stdarg : va_list, va_start, va_arg, va_end;
			va_list args;
			va_start(args, flags);
			mode = va_arg!int(args);
			va_end(args);
		}
		long r = syscall(SYS.openat, -100, cast(long)path, cast(long)flags, cast(long)mode);
		result = cast(int)r;
	}
	else
	{
		result = -1;
	}
	if (result < 0)
	{
		errno = cast(int)(-result);
		return -1;
	}
	return result;
}
