module posix.getcwd;

// Only X86_64 and AArch64 are supported targets: the Makefile has no other
// ARCH entries and syscall() (sys/linux/syscalls.d) executes syscalls only
// for those two, returning -1 elsewhere, which this wrapper would report as
// a bogus errno. Like posix/sys/stat.d, this module does not compile on
// other targets instead of falling back.
version (Linux_Musl)
{
	version (X86_64)
	{
	}
	else version (AArch64)
	{
	}
	else
		static assert(0, "posix.getcwd: only X86_64 and AArch64 are supported targets");
}

version (Linux_Musl):
extern (C):
@system:
nothrow:
@nogc:

import errno : errno, EINVAL, ENOENT;
import stdlib : malloc, free;
import sys.linux.syscalls : SYS, syscall;

// getcwd implementation for Linux_Musl.
//
// Copies the current working directory path, NUL-terminated, into buf.
// If buf is null, size bytes are allocated with malloc() and the caller
// owns the returned pointer. Returns buf on success; on failure returns
// null with errno set: EINVAL for size zero with a caller-provided buffer
// (POSIX; the raw syscall returns ERANGE), ERANGE when size is too small,
// or ENOENT when the kernel result is not an absolute path. A buffer
// allocated here is freed again on failure so it never leaks. Declared
// in posix/unistd.d like the other <unistd.h> interfaces.
//
// getcwd(null, 0) is not supported: malloc(0) gives a minimal block and
// the syscall fails with ERANGE, while musl (PATH_MAX stack buffer) and
// glibc (dynamic growth) succeed.
char* getcwd(char* buf, size_t size)
{
	bool allocated = false;
	if (buf is null)
	{
		buf = cast(char*)malloc(size);
		if (buf is null)
			return null; // malloc() already set errno = ENOMEM
		allocated = true;
	}
	else if (size == 0)
	{
		// POSIX [EINVAL] size zero; the raw syscall returns ERANGE, so
		// check in userspace like musl and glibc (null buf keeps the
		// syscall behavior above)
		errno = EINVAL;
		return null;
	}
	long r = syscall(SYS.getcwd, cast(long)buf, cast(long)size);
	if (r < 0)
	{
		if (allocated)
			free(buf);
		errno = cast(int)(-r);
		return null;
	}
	if (r == 0 || buf[0] != '/')
	{
		// The kernel prefixes "(unreachable)" when the cwd is outside the
		// process root (chroot without chdir); getcwd must return an
		// absolute path, so fail with ENOENT like musl
		if (allocated)
			free(buf);
		errno = ENOENT;
		return null;
	}
	return buf;
}
