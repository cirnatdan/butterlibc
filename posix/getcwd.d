module posix.getcwd;

version (Linux_Musl):
extern (C):
@system:
nothrow:
@nogc:

import errno : errno;
import stdlib : malloc, free;
import sys.linux.syscalls : SYS, syscall;

// getcwd implementation for Linux_Musl.
//
// Copies the current working directory path, NUL-terminated, into buf.
// If buf is null, size bytes are allocated with malloc() and the caller
// owns the returned pointer. Returns buf on success; on failure returns
// null with errno set from the syscall's negative return value (ERANGE
// when size is too small). A buffer allocated here is freed again on
// failure, like musl's getcwd. Declared in posix/unistd.d like the other
// <unistd.h> interfaces.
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
	long r = syscall(SYS.getcwd, cast(long)buf, cast(long)size);
	if (r < 0)
	{
		if (allocated)
			free(buf);
		errno = cast(int)(-r);
		return null;
	}
	return buf;
}
