import stdio : FILE;
import stdio.printf;

extern(C) @nogc nothrow void __assert(const char* file, const char* expr, uint line);

extern(C) @nogc nothrow FILE* fopen(const char* filename, const char* mode);
extern(C) @nogc nothrow int fclose(FILE* stream);
extern(C) @nogc nothrow size_t fread(void* ptr, size_t size, size_t nmemb, FILE* stream);
extern(C) @nogc nothrow char* fgets(char* s, int n, FILE* stream);
extern(C) @nogc nothrow int ferror(FILE* stream);
extern(C) @nogc nothrow int feof(FILE* stream);
extern(C) @nogc nothrow int fflush(FILE* stream);
extern(C) @nogc nothrow int putc(int c, FILE* stream);
extern(C) @nogc nothrow int fputs(const char* s, FILE* stream);

// unlink via direct syscall (posix unlink not yet implemented)
extern(C) @nogc nothrow long syscall(long number, ...);
import sys.linux.syscalls : SYS;

// minimal lseek for __stdio_seek (referenced by stdin/stdout/stderr data)
extern(C) @nogc nothrow long lseek(int fd, long offset, int whence)
{
	return syscall(SYS.lseek, fd, offset, whence);
}

@nogc
extern (C) void test_stdio_bounds() {
	// Bounded %s reads: precision must limit output before dereferencing
	const char* s = "abcdef";
	const char[25] expected_str = "[  abc][ab   ][][abcdef]";
	char[64] b;
	int r = snprintf_(b.ptr, b.length, "[%5.3s][%-5.2s][%.0s][%s]", s, s, s, s);
	bool ok = r == 24;
	for (size_t i = 0; i < expected_str.length && (expected_str[i] || b[i]); i++)
		if (expected_str[i] != b[i]) { ok = false; break; }
	if (!ok) __assert(__FILE__.ptr, "bounded %s check".ptr, __LINE__);
	printf("bounded %%s ret=%d out=%s\n", r, b.ptr);
}

@nogc
extern (C) void test_stdio_streams() {
	// per-run private temp directory to avoid collisions and symlink attacks
	char[64] dirbuf;
	snprintf_(dirbuf.ptr, dirbuf.length, "/tmp/butterlibc_test_%d", cast(int)syscall(SYS.getpid));
	const char* dir = dirbuf.ptr;
	version (AArch64)
	{
		if (syscall(SYS.mkdirat, -100 /*AT_FDCWD*/, cast(long)dir, 448 /*0700*/) < 0)
			__assert(__FILE__.ptr, "mkdir".ptr, __LINE__);
	}
	else
	{
		if (syscall(SYS.mkdir, cast(long)dir, 448 /*0700*/) < 0)
			__assert(__FILE__.ptr, "mkdir".ptr, __LINE__);
	}

	char[80] pathbuf;
	snprintf_(pathbuf.ptr, pathbuf.length, "%s/stream.txt", dir);
	const char* path = pathbuf.ptr;
	const char* content = "hello streams\nline two\n";

	// write: fopen "w", fputs, fflush, fclose
	FILE* wf = fopen(path, "w");
	if (!wf) __assert(__FILE__.ptr, "fopen write".ptr, __LINE__);
	int r = fputs(content, wf);
	if (r == -1 /*EOF*/) __assert(__FILE__.ptr, "fputs".ptr, __LINE__);
	if (fflush(wf) != 0) __assert(__FILE__.ptr, "fflush write".ptr, __LINE__);
	if (fclose(wf) != 0) __assert(__FILE__.ptr, "fclose write".ptr, __LINE__);
	printf("stdio_streams: wrote %s", content);

	// read back: fopen "r", fgets, fread, check ferror/feof
	FILE* rf = fopen(path, "r");
	if (!rf) __assert(__FILE__.ptr, "fopen read".ptr, __LINE__);

	char[128] linebuf;
	char* got = fgets(linebuf.ptr, cast(int)linebuf.length, rf);
	if (!got) __assert(__FILE__.ptr, "fgets line1 null".ptr, __LINE__);
	// verify first line
	const char* exp1 = "hello streams\n";
	bool ok = true;
	for (size_t i = 0; exp1[i] || linebuf[i]; i++)
		if (exp1[i] != linebuf[i]) { ok = false; break; }
	if (!ok) __assert(__FILE__.ptr, "fgets line1 content".ptr, __LINE__);

	// read second line
	got = fgets(linebuf.ptr, cast(int)linebuf.length, rf);
	if (!got) __assert(__FILE__.ptr, "fgets line2 null".ptr, __LINE__);
	const char* exp2 = "line two\n";
	ok = true;
	for (size_t i = 0; exp2[i] || linebuf[i]; i++)
		if (exp2[i] != linebuf[i]) { ok = false; break; }
	if (!ok) __assert(__FILE__.ptr, "fgets line2 content".ptr, __LINE__);

	// third fgets at EOF should return null
	got = fgets(linebuf.ptr, cast(int)linebuf.length, rf);
	if (got !is null) __assert(__FILE__.ptr, "fgets EOF should be null".ptr, __LINE__);
	if (!feof(rf)) __assert(__FILE__.ptr, "feof should be set".ptr, __LINE__);
	if (ferror(rf)) __assert(__FILE__.ptr, "ferror should not be set".ptr, __LINE__);

	fclose(rf);

	// ferror on a bad stream: fopen nonexistent file inside the private dir
	char[96] badbuf;
	snprintf_(badbuf.ptr, badbuf.length, "%s/no_such_file.txt", dir);
	FILE* bad = fopen(badbuf.ptr, "r");
	if (bad !is null) __assert(__FILE__.ptr, "fopen nonexistent should fail".ptr, __LINE__);

	// putc test: write a char via putc, flush, read back
	FILE* pf = fopen(path, "w");
	if (!pf) __assert(__FILE__.ptr, "fopen putc write".ptr, __LINE__);
	if (putc('X', pf) != 'X') __assert(__FILE__.ptr, "putc X".ptr, __LINE__);
	if (fflush(pf) != 0) __assert(__FILE__.ptr, "fflush putc".ptr, __LINE__);
	fclose(pf);

	FILE* pf2 = fopen(path, "r");
	if (!pf2) __assert(__FILE__.ptr, "fopen putc read".ptr, __LINE__);
	char[4] pbuf;
	size_t n = fread(pbuf.ptr, 1, 1, pf2);
	if (n != 1 || pbuf[0] != 'X') __assert(__FILE__.ptr, "fread putc char".ptr, __LINE__);
	fclose(pf2);

	version (AArch64)
	{
		syscall(SYS.unlinkat, -100 /*AT_FDCWD*/, cast(long)path, 0);
		syscall(SYS.unlinkat, -100, cast(long)dir, 512 /*AT_REMOVEDIR=0x200*/);
	}
	else
	{
		syscall(SYS.unlink, cast(long)path);
		syscall(SYS.rmdir, cast(long)dir);
	}
	printf("stdio_streams: all checks passed\n");
}
