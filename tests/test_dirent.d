import stdio.printf;
import errno : errno, ENOENT, ENOTDIR;
import posix.dirent : DIR, dirent, opendir, readdir, closedir, scandir, alphasort;
import stdlib : free;
import string : strcmp;
import sys.linux.syscalls : SYS;

extern(C) @nogc nothrow void __assert(const char* file, const char* expr, uint line);
// mkdir/rmdir via direct syscall (posix wrappers not yet implemented),
// same pattern as tests/test_stat.d
extern(C) @nogc nothrow long syscall(long number, ...);

@nogc
extern (C) void test_dirent()
{
	// opendir(".") + readdir loop: counts every entry, including "." and ".."
	DIR* d = opendir(".");
	if (d is null)
		__assert(__FILE__.ptr, "opendir(.) returns non-null".ptr, __LINE__);
	int count = 0;
	dirent* de;
	while ((de = readdir(d)) !is null)
		count++;
	if (count == 0)
		__assert(__FILE__.ptr, "readdir loop counts at least one entry".ptr, __LINE__);
	// after EOF, readdir keeps returning null without error
	errno = 0;
	if (readdir(d) !is null || errno != 0)
		__assert(__FILE__.ptr, "readdir after EOF -> null, errno unchanged".ptr, __LINE__);
	if (closedir(d) != 0)
		__assert(__FILE__.ptr, "closedir returns 0".ptr, __LINE__);

	// opendir on a missing path: null + ENOENT
	errno = 0;
	if (opendir("/nonexistent") !is null || errno != ENOENT)
		__assert(__FILE__.ptr, "opendir(/nonexistent) -> null, errno ENOENT".ptr, __LINE__);

	// opendir on a non-directory: null + ENOTDIR (O_DIRECTORY validation)
	errno = 0;
	if (opendir("/dev/null") !is null || errno != ENOTDIR)
		__assert(__FILE__.ptr, "opendir(/dev/null) -> null, errno ENOTDIR".ptr, __LINE__);

	// a directory removed while open: getdents64 returns ENOENT, which
	// readdir must treat as end-of-directory (null, errno unchanged),
	// like musl's src/dirent/readdir.c
	char[64] pathbuf;
	snprintf_(pathbuf.ptr, pathbuf.length, "butterlibc_test_dirent_%d.dir", cast(int)syscall(SYS.getpid));
	const char* path = pathbuf.ptr;
	version (AArch64)
	{
		// aarch64 has no mkdir/rmdir syscalls; use mkdirat/unlinkat with
		// AT_FDCWD (-100) and AT_REMOVEDIR (0x200)
		if (syscall(SYS.mkdirat, cast(long)(-100), cast(long)path, cast(long)0x1ff) < 0)
			__assert(__FILE__.ptr, "mkdirat temp dir".ptr, __LINE__);
	}
	else
	{
		if (syscall(SYS.mkdir, cast(long)path, cast(long)0x1ff) < 0)
			__assert(__FILE__.ptr, "mkdir temp dir".ptr, __LINE__);
	}
	DIR* dd = opendir(path);
	if (dd is null)
		__assert(__FILE__.ptr, "opendir temp dir".ptr, __LINE__);
	version (AArch64)
		syscall(SYS.unlinkat, cast(long)(-100), cast(long)path, cast(long)0x200);
	else
		syscall(SYS.rmdir, cast(long)path);
	errno = 0;
	if (readdir(dd) !is null || errno != 0)
		__assert(__FILE__.ptr, "readdir on removed dir -> null (EOF), errno unchanged".ptr, __LINE__);
	if (closedir(dd) != 0)
		__assert(__FILE__.ptr, "closedir removed dir returns 0".ptr, __LINE__);

	// scandir(".") with alphasort: same entry count as the readdir loop,
	// and the names come out in ascending strcmp order
	dirent** list = null;
	int n = scandir(".", &list, null, &alphasort);
	if (n < 0)
		__assert(__FILE__.ptr, "scandir(.) returns non-negative".ptr, __LINE__);
	if (n != count)
		__assert(__FILE__.ptr, "scandir count matches readdir count".ptr, __LINE__);
	for (int i = 1; i < n; i++)
		if (strcmp(list[i - 1].d_name.ptr, list[i].d_name.ptr) > 0)
			__assert(__FILE__.ptr, "scandir+alphasort result is sorted".ptr, __LINE__);
	for (int i = 0; i < n; i++)
		free(list[i]);
	free(list);

	// scandir on a missing path: -1 + ENOENT
	errno = 0;
	dirent** bad = null;
	if (scandir("/nonexistent", &bad, null, null) != -1 || errno != ENOENT)
		__assert(__FILE__.ptr, "scandir(/nonexistent) -> -1, errno ENOENT".ptr, __LINE__);

	printf("dirent ok (%d entries)\n", count);
}
