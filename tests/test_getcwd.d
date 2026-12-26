import stdio.printf;
import errno : errno, ERANGE, EINVAL;
import posix.getcwd : getcwd;
import stdlib : free;

extern(C) @nogc nothrow void __assert(const char* file, const char* expr, uint line);

@nogc
extern (C) void test_getcwd()
{
	// caller-provided buffer: returns buf, path is absolute and non-empty
	char[4096] buf;
	char* p = getcwd(buf.ptr, buf.length);
	if (p is null)
		__assert(__FILE__.ptr, "getcwd(buf, size) returns non-null".ptr, __LINE__);
	if (p != buf.ptr)
		__assert(__FILE__.ptr, "getcwd returns the caller's buffer".ptr, __LINE__);
	if (buf[0] == '\0')
		__assert(__FILE__.ptr, "getcwd path is non-empty".ptr, __LINE__);
	if (buf[0] != '/')
		__assert(__FILE__.ptr, "getcwd path starts with '/'".ptr, __LINE__);

	// size too small: null + ERANGE (even "/" needs 2 bytes with the NUL)
	if (getcwd(buf.ptr, 1) !is null || errno != ERANGE)
		__assert(__FILE__.ptr, "getcwd(buf, 1) -> null, errno ERANGE".ptr, __LINE__);

	// size zero with a caller-provided buffer: POSIX EINVAL, checked in
	// userspace like musl/glibc (the raw syscall returns ERANGE)
	if (getcwd(buf.ptr, 0) !is null || errno != EINVAL)
		__assert(__FILE__.ptr, "getcwd(buf, 0) -> null, errno EINVAL".ptr, __LINE__);

	// null buf: buffer is malloc'd, caller frees it
	char* m = getcwd(null, 4096);
	if (m is null || m[0] != '/')
		__assert(__FILE__.ptr, "getcwd(null, size) -> malloc'd absolute path".ptr, __LINE__);
	free(m);

	printf("getcwd ok (cwd=%s)\n", buf.ptr);
}
