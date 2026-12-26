import stdio.printf;
import stdio : FILE, O_RDONLY;
import errno : errno, ENOENT, EBADF;
import posix.sys.open : open;
import posix.sys.stat : stat, fstat, lstat, stat_t;
import sys.linux.syscalls : SYS;

extern(C) @nogc nothrow void __assert(const char* file, const char* expr, uint line);
extern(C) @nogc nothrow FILE* fopen(const char* filename, const char* mode);
extern(C) @nogc nothrow int fclose(FILE* stream);
extern(C) @nogc nothrow int fputs(const char* s, FILE* stream);
extern(C) @nogc nothrow int fflush(FILE* stream);
// close/unlink/symlink via direct syscall (posix wrappers not yet implemented)
extern(C) @nogc nothrow long syscall(long number, ...);

// S_IFMT/S_IFREG/S_IFLNK from musl <sys/stat.h> (octal 0170000/0100000/0120000)
enum uint S_IFMT = 0xF000;
enum uint S_IFREG = 0x8000;
enum uint S_IFLNK = 0xA000;

@nogc
extern (C) void test_stat()
{
	// temp file in cwd with known content, named per-process like
	// test_stdio.d's temp dir so concurrent runs cannot collide
	// (fwrite is a stub in this libc, so write with fputs + fflush like
	// test_stdio.d does; fclose does not flush)
	char[64] pathbuf;
	snprintf_(pathbuf.ptr, pathbuf.length, "butterlibc_test_stat_%d.tmp", cast(int)syscall(SYS.getpid));
	const char* path = pathbuf.ptr;
	const char[] content = "hello stat";
	FILE* f = fopen(path, "w");
	if (f is null) __assert(__FILE__.ptr, "fopen temp file".ptr, __LINE__);
	if (fputs(content.ptr, f) == -1 /*EOF*/)
		__assert(__FILE__.ptr, "fputs temp file".ptr, __LINE__);
	if (fflush(f) != 0) __assert(__FILE__.ptr, "fflush temp file".ptr, __LINE__);
	if (fclose(f) != 0) __assert(__FILE__.ptr, "fclose temp file".ptr, __LINE__);

	// stat: size matches bytes written, and S_ISREG
	stat_t st;
	if (stat(path, &st) != 0)
		__assert(__FILE__.ptr, "stat temp file".ptr, __LINE__);
	if (st.st_size != cast(long)content.length)
		__assert(__FILE__.ptr, "stat st_size matches bytes written".ptr, __LINE__);
	if ((st.st_mode & S_IFMT) != S_IFREG)
		__assert(__FILE__.ptr, "stat S_ISREG".ptr, __LINE__);
	uint mode = st.st_mode;

	// lstat on a regular file reports the same size and type
	stat_t lst;
	if (lstat(path, &lst) != 0)
		__assert(__FILE__.ptr, "lstat temp file".ptr, __LINE__);
	if (lst.st_size != st.st_size || (lst.st_mode & S_IFMT) != S_IFREG)
		__assert(__FILE__.ptr, "lstat matches stat".ptr, __LINE__);

	// fstat on an open fd reports the same size
	int fd = open(path, O_RDONLY);
	if (fd < 0) __assert(__FILE__.ptr, "open temp file".ptr, __LINE__);
	stat_t fst;
	if (fstat(fd, &fst) != 0)
		__assert(__FILE__.ptr, "fstat temp file".ptr, __LINE__);
	if (fst.st_size != st.st_size)
		__assert(__FILE__.ptr, "fstat st_size matches stat".ptr, __LINE__);
	syscall(SYS.close, cast(long)fd);

	// error paths: bad fd -> EBADF, missing path -> ENOENT
	if (fstat(-1, &fst) != -1 || errno != EBADF)
		__assert(__FILE__.ptr, "fstat(-1) -> -1, errno EBADF".ptr, __LINE__);
	if (stat("/nonexistent", &st) != -1 || errno != ENOENT)
		__assert(__FILE__.ptr, "stat /nonexistent -> -1, errno ENOENT".ptr, __LINE__);
	if (lstat("/nonexistent", &lst) != -1 || errno != ENOENT)
		__assert(__FILE__.ptr, "lstat /nonexistent -> -1, errno ENOENT".ptr, __LINE__);

	version (X86_64)
	{
		// lstat must not follow the final symlink; stat must follow it
		// (the aarch64 SYS enum has no symlink/symlinkat, and aarch64 is
		// compile-checked only, so this runs on x86_64)
		char[64] linkbuf;
		snprintf_(linkbuf.ptr, linkbuf.length, "butterlibc_test_stat_%d.link", cast(int)syscall(SYS.getpid));
		const char* linkpath = linkbuf.ptr;
		if (syscall(SYS.symlink, cast(long)path, cast(long)linkpath) < 0)
			__assert(__FILE__.ptr, "symlink temp link".ptr, __LINE__);
		stat_t lst2;
		if (lstat(linkpath, &lst2) != 0 || (lst2.st_mode & S_IFMT) != S_IFLNK)
			__assert(__FILE__.ptr, "lstat does not follow symlink".ptr, __LINE__);
		stat_t st2;
		if (stat(linkpath, &st2) != 0 || (st2.st_mode & S_IFMT) != S_IFREG
			|| st2.st_size != cast(long)content.length)
			__assert(__FILE__.ptr, "stat follows symlink".ptr, __LINE__);
		syscall(SYS.unlink, cast(long)linkpath);
	}

	// remove the temp file
	version (AArch64)
		syscall(SYS.unlinkat, cast(long)(-100) /*AT_FDCWD*/, cast(long)path, cast(long)0);
	else
		syscall(SYS.unlink, cast(long)path);

	printf("stat ok (size=%d mode=%o)\n", cast(int)content.length, mode);
}
