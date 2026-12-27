import stdio.printf;
import stdio : O_WRONLY, O_CREAT;
import errno : errno, ENOENT, ENOTDIR, EDOM;
import posix.dirent : DIR, dirent, opendir, readdir, closedir, scandir, alphasort;
import posix.sys.open : open;
import stdlib : free;
import string : strcmp;
import sys.linux.syscalls : SYS;

extern(C) @nogc nothrow void __assert(const char* file, const char* expr, uint line);
// mkdir/rmdir/unlink/close via direct syscall (posix wrappers not yet
// implemented), same pattern as tests/test_stat.d
extern(C) @nogc nothrow long syscall(long number, ...);

// aarch64 has no mkdir/rmdir/unlink syscalls, only the *at variants with
// AT_FDCWD (-100); AT_REMOVEDIR is 0x200
@nogc nothrow private long make_dir(const char* path)
{
	version (AArch64)
		return syscall(SYS.mkdirat, cast(long)(-100), cast(long)path, cast(long)0x1ff);
	else
		return syscall(SYS.mkdir, cast(long)path, cast(long)0x1ff);
}

@nogc nothrow private long remove_dir(const char* path)
{
	version (AArch64)
		return syscall(SYS.unlinkat, cast(long)(-100), cast(long)path, cast(long)0x200);
	else
		return syscall(SYS.rmdir, cast(long)path);
}

@nogc nothrow private long unlink_path(const char* path)
{
	version (AArch64)
		return syscall(SYS.unlinkat, cast(long)(-100), cast(long)path, cast(long)0);
	else
		return syscall(SYS.unlink, cast(long)path);
}

// filler file names for the multi-refill test: FILLLEN 'q' chars plus a
// 3-digit index, so every name is FILLLEN+3 = 223 chars and unique
enum int FILLLEN = 220;
enum int NFILLER = 200;

@nogc nothrow private void filler_name(char* buf, int i)
{
	foreach (j; 0 .. FILLLEN)
		buf[j] = 'q';
	buf[FILLLEN] = cast(char)('0' + (i / 100) % 10);
	buf[FILLLEN + 1] = cast(char)('0' + (i / 10) % 10);
	buf[FILLLEN + 2] = cast(char)('0' + i % 10);
	buf[FILLLEN + 3] = '\0';
}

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
	if (make_dir(path) < 0)
		__assert(__FILE__.ptr, "mkdir temp dir".ptr, __LINE__);
	DIR* dd = opendir(path);
	if (dd is null)
		__assert(__FILE__.ptr, "opendir temp dir".ptr, __LINE__);
	remove_dir(path);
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

	// a successful scandir restores the caller's errno (musl
	// src/dirent/scandir.c: "cmp() and caller must not observe that
	// errno was set to 0"); the loop's errno = 0 must not leak out
	errno = EDOM;
	dirent** elist = null;
	int en = scandir(".", &elist, null, null);
	if (en < 0 || errno != EDOM)
		__assert(__FILE__.ptr, "scandir success preserves caller errno".ptr, __LINE__);
	for (int i = 0; i < en; i++)
		free(elist[i]);
	free(elist);

	// scandir on a missing path: -1 + ENOENT
	errno = 0;
	dirent** bad = null;
	if (scandir("/nonexistent", &bad, null, null) != -1 || errno != ENOENT)
		__assert(__FILE__.ptr, "scandir(/nonexistent) -> -1, errno ENOENT".ptr, __LINE__);

	// multi-refill: the repo root never overflows one 32KB getdents64
	// buffer, so without this readdir's refill path is only exercised at
	// EOF. A 223-char name makes a 248-byte record (the kernel's
	// filldir64: align8(19 + namelen + 1)), so NFILLER files plus "." and
	// ".." span two buffers. Check the count and that every created name
	// appears exactly once - a plain count cannot catch records dropped
	// or duplicated at a refill boundary. Created in /tmp so an assert
	// failure cannot leak 200 files into the repo.
	char[128] dirbuf;
	snprintf_(dirbuf.ptr, dirbuf.length, "/tmp/butterlibc_test_dirent_filler_%d", cast(int)syscall(SYS.getpid));
	const char* fillerDir = dirbuf.ptr;
	if (make_dir(fillerDir) < 0)
		__assert(__FILE__.ptr, "mkdir filler dir".ptr, __LINE__);
	char[FILLLEN + 4] namebuf;
	char[512] filebuf;
	foreach (i; 0 .. NFILLER)
	{
		filler_name(namebuf.ptr, i);
		snprintf_(filebuf.ptr, filebuf.length, "%s/%s", fillerDir, namebuf.ptr);
		int fd = open(filebuf.ptr, O_WRONLY | O_CREAT, 0x1a4); // 0644
		if (fd < 0)
			__assert(__FILE__.ptr, "create filler file".ptr, __LINE__);
		syscall(SYS.close, cast(long)fd);
	}
	DIR* fdir = opendir(fillerDir);
	if (fdir is null)
		__assert(__FILE__.ptr, "opendir filler dir".ptr, __LINE__);
	int fcount = 0;
	while (readdir(fdir) !is null)
		fcount++;
	if (closedir(fdir) != 0)
		__assert(__FILE__.ptr, "closedir filler dir".ptr, __LINE__);
	if (fcount != NFILLER + 2)
		__assert(__FILE__.ptr, "readdir multi-refill count".ptr, __LINE__);
	dirent** flist = null;
	int fn = scandir(fillerDir, &flist, null, &alphasort);
	if (fn != NFILLER + 2)
		__assert(__FILE__.ptr, "scandir multi-refill count".ptr, __LINE__);
	foreach (i; 0 .. NFILLER)
	{
		filler_name(namebuf.ptr, i);
		int seen = 0;
		foreach (j; 0 .. fn)
			if (strcmp(flist[j].d_name.ptr, namebuf.ptr) == 0)
				seen++;
		if (seen != 1)
			__assert(__FILE__.ptr, "filler name appears exactly once".ptr, __LINE__);
	}
	for (int i = 0; i < fn; i++)
		free(flist[i]);
	free(flist);
	foreach (i; 0 .. NFILLER)
	{
		filler_name(namebuf.ptr, i);
		snprintf_(filebuf.ptr, filebuf.length, "%s/%s", fillerDir, namebuf.ptr);
		unlink_path(filebuf.ptr);
	}
	remove_dir(fillerDir);
	printf("dirent refill ok (%d files across buffers)\n", NFILLER);

	printf("dirent ok (%d entries)\n", count);
}
