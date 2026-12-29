import stdio : FILE, SEEK_SET, SEEK_CUR, SEEK_END, EOF;
import stdio.printf;
import errno : errno, ENOSPC;
import string : strncmp;
import stdarg;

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
extern(C) @nogc nothrow int fseek(FILE* stream, long offset, int whence);
extern(C) @nogc nothrow long ftell(FILE* stream);
extern(C) @nogc nothrow void rewind(FILE* stream);
extern(C) @nogc nothrow int ungetc(int c, FILE* stream);

// unlink via direct syscall (posix unlink not yet implemented)
extern(C) @nogc nothrow long syscall(long number, ...);
import sys.linux.syscalls : SYS;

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

@nogc
extern (C) void test_stdio_seek() {
	// per-run private temp directory, same pattern as test_stdio_streams
	char[64] dirbuf;
	snprintf_(dirbuf.ptr, dirbuf.length, "/tmp/butterlibc_seek_%d", cast(int)syscall(SYS.getpid));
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
	snprintf_(pathbuf.ptr, pathbuf.length, "%s/seek.txt", dir);
	const char* path = pathbuf.ptr;

	// write side: putc buffers without flushing, so ftell must count the
	// pending buffered bytes even though the fd offset is still 0
	FILE* wf = fopen(path, "w");
	if (!wf) __assert(__FILE__.ptr, "fopen seek write".ptr, __LINE__);
	if (putc('A', wf) != 'A') __assert(__FILE__.ptr, "putc A".ptr, __LINE__);
	if (putc('B', wf) != 'B') __assert(__FILE__.ptr, "putc B".ptr, __LINE__);
	if (ftell(wf) != 2) __assert(__FILE__.ptr, "ftell counts pending write buffer".ptr, __LINE__);

	// rewind flushes the pending bytes and seeks back to 0
	rewind(wf);
	if (ftell(wf) != 0) __assert(__FILE__.ptr, "ftell after rewind".ptr, __LINE__);
	if (fclose(wf) != 0) __assert(__FILE__.ptr, "fclose seek write".ptr, __LINE__);

	// read side: the bytes flushed by rewind must be in the file
	FILE* rf = fopen(path, "r");
	if (!rf) __assert(__FILE__.ptr, "fopen seek read".ptr, __LINE__);
	char[8] rbuf;
	size_t n = fread(rbuf.ptr, 1, 2, rf);
	if (n != 2 || rbuf[0] != 'A' || rbuf[1] != 'B')
		__assert(__FILE__.ptr, "read back flushed bytes".ptr, __LINE__);
	if (ftell(rf) != 2) __assert(__FILE__.ptr, "ftell after reading 2".ptr, __LINE__);

	// fseek SEEK_SET + ftell, then read the same bytes again
	if (fseek(rf, 0, SEEK_SET) != 0) __assert(__FILE__.ptr, "fseek SEEK_SET".ptr, __LINE__);
	if (ftell(rf) != 0) __assert(__FILE__.ptr, "ftell after SEEK_SET".ptr, __LINE__);
	n = fread(rbuf.ptr, 1, 2, rf);
	if (n != 2 || rbuf[0] != 'A' || rbuf[1] != 'B')
		__assert(__FILE__.ptr, "re-read after SEEK_SET".ptr, __LINE__);

	// fseek SEEK_END and SEEK_CUR
	if (fseek(rf, 0, SEEK_END) != 0) __assert(__FILE__.ptr, "fseek SEEK_END".ptr, __LINE__);
	if (ftell(rf) != 2) __assert(__FILE__.ptr, "ftell at SEEK_END".ptr, __LINE__);
	if (fseek(rf, -1, SEEK_CUR) != 0) __assert(__FILE__.ptr, "fseek SEEK_CUR -1".ptr, __LINE__);
	if (ftell(rf) != 1) __assert(__FILE__.ptr, "ftell after SEEK_CUR -1".ptr, __LINE__);

	// invalid whence must fail
	if (fseek(rf, 0, 99) != -1) __assert(__FILE__.ptr, "fseek bad whence must fail".ptr, __LINE__);

	// ungetc pushback: ftell counts it and fseek SEEK_CUR honors it
	// (adjusting for the unread buffer) before discarding it
	rewind(rf);
	n = fread(rbuf.ptr, 1, 1, rf);
	if (n != 1 || rbuf[0] != 'A') __assert(__FILE__.ptr, "read A before ungetc".ptr, __LINE__);
	if (ungetc('A', rf) == EOF) __assert(__FILE__.ptr, "ungetc A".ptr, __LINE__);
	if (ftell(rf) != 0) __assert(__FILE__.ptr, "ftell counts ungetc pushback".ptr, __LINE__);
	if (fseek(rf, 0, SEEK_CUR) != 0) __assert(__FILE__.ptr, "fseek SEEK_CUR with pushback".ptr, __LINE__);
	if (ftell(rf) != 0) __assert(__FILE__.ptr, "ftell after pushback seek".ptr, __LINE__);
	n = fread(rbuf.ptr, 1, 1, rf);
	if (n != 1 || rbuf[0] != 'A') __assert(__FILE__.ptr, "re-read after pushback seek".ptr, __LINE__);

	// rewind clears EOF: read to EOF, rewind, position is back at 0
	n = fread(rbuf.ptr, 1, 8, rf);
	if (!feof(rf)) __assert(__FILE__.ptr, "feof after reading past end".ptr, __LINE__);
	rewind(rf);
	if (feof(rf)) __assert(__FILE__.ptr, "rewind must clear EOF".ptr, __LINE__);
	if (ftell(rf) != 0) __assert(__FILE__.ptr, "ftell after EOF rewind".ptr, __LINE__);

	// fseek beyond EOF is allowed; reading there returns 0 and sets EOF
	if (fseek(rf, 10, SEEK_SET) != 0) __assert(__FILE__.ptr, "fseek beyond EOF".ptr, __LINE__);
	if (ftell(rf) != 10) __assert(__FILE__.ptr, "ftell beyond EOF".ptr, __LINE__);
	n = fread(rbuf.ptr, 1, 1, rf);
	if (n != 0 || !feof(rf)) __assert(__FILE__.ptr, "read beyond EOF must return 0 and set EOF".ptr, __LINE__);

	if (fclose(rf) != 0) __assert(__FILE__.ptr, "fclose seek read".ptr, __LINE__);

	// append mode: with output pending, ftell bases the position on
	// SEEK_END because O_APPEND places the buffered bytes at EOF
	FILE* af = fopen(path, "a");
	if (!af) __assert(__FILE__.ptr, "fopen append".ptr, __LINE__);
	if (putc('C', af) != 'C') __assert(__FILE__.ptr, "putc append".ptr, __LINE__);
	if (ftell(af) != 3) __assert(__FILE__.ptr, "ftell append pending uses SEEK_END".ptr, __LINE__);
	if (fclose(af) != 0) __assert(__FILE__.ptr, "fclose append".ptr, __LINE__);
	// the appended byte must have landed at EOF: file is now "ABC"
	FILE* vf = fopen(path, "r");
	if (!vf) __assert(__FILE__.ptr, "fopen append verify".ptr, __LINE__);
	char[4] vbuf;
	n = fread(vbuf.ptr, 1, 3, vf);
	if (n != 3 || vbuf[0] != 'A' || vbuf[1] != 'B' || vbuf[2] != 'C')
		__assert(__FILE__.ptr, "append wrote at EOF".ptr, __LINE__);
	fclose(vf);

	// update stream ("r+"): buffered write first, then a positioning
	// fseek (the C update-stream contract requires a positioning call
	// between output and input), then input — ftell must count the read
	// and write windows independently and fseek must flush the pending
	// write before repositioning
	FILE* uf = fopen(path, "r+");
	if (!uf) __assert(__FILE__.ptr, "fopen update".ptr, __LINE__);
	if (putc('Z', uf) != 'Z') __assert(__FILE__.ptr, "update putc Z".ptr, __LINE__);
	if (ftell(uf) != 1) __assert(__FILE__.ptr, "ftell update counts pending write".ptr, __LINE__);
	if (fseek(uf, 0, SEEK_SET) != 0) __assert(__FILE__.ptr, "update fseek flushes pending write".ptr, __LINE__);
	if (ftell(uf) != 0) __assert(__FILE__.ptr, "ftell after update fseek".ptr, __LINE__);
	n = fread(rbuf.ptr, 1, 2, uf);
	if (n != 2 || rbuf[0] != 'Z' || rbuf[1] != 'B')
		__assert(__FILE__.ptr, "update wrote over A".ptr, __LINE__);
	if (fclose(uf) != 0) __assert(__FILE__.ptr, "fclose update".ptr, __LINE__);

	// fseek flush failure sets errno: /dev/full fails every write with
	// ENOSPC (skipped when /dev/full is unavailable)
	FILE* full = fopen("/dev/full", "w");
	if (full !is null)
	{
		if (putc('X', full) != 'X') __assert(__FILE__.ptr, "putc dev-full".ptr, __LINE__);
		errno = 0;
		if (fseek(full, 0, SEEK_SET) != -1) __assert(__FILE__.ptr, "fseek dev-full must fail".ptr, __LINE__);
		if (errno != ENOSPC) __assert(__FILE__.ptr, "fseek dev-full sets errno ENOSPC".ptr, __LINE__);
		if (!ferror(full)) __assert(__FILE__.ptr, "fseek write failure must set F_ERR".ptr, __LINE__);
		rewind(full);
		if (ferror(full)) __assert(__FILE__.ptr, "rewind must clear F_ERR".ptr, __LINE__);
		fclose(full);
	}
	else
	{
		printf("stdio_seek: /dev/full unavailable, flush-error test skipped\n");
	}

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
	printf("stdio_seek: all checks passed\n");
}

// va_list forwarders: a va_list can only be produced inside a variadic
// function, so these exercise the C-ABI vsnprintf/vsprintf exports
@nogc
extern(C) int call_cabi_vsnprintf(char* buf, size_t count, const char* fmt, ...)
{
	va_list va;
	va_start(va, fmt);
	const int r = vsnprintf(buf, count, fmt, va);
	va_end(va);
	return r;
}

@nogc
extern(C) int call_cabi_vsprintf(char* buf, const char* fmt, ...)
{
	va_list va;
	va_start(va, fmt);
	const int r = vsprintf(buf, fmt, va);
	va_end(va);
	return r;
}

@nogc
extern (C) void test_stdio_cabi_printf() {
	char[32] b;
	// string literals are dynamic arrays in D, which cannot be passed to
	// extern(C) varargs — bind them to const char* first (same pattern as
	// the existing tests)
	const char* x = "x";
	const char* k = "k";
	const char* a = "a";
	const char* v = "v";

	// C-ABI snprintf truncation: count=5 fits 4 chars + NUL, but the
	// return value is the would-have-been length (C99 semantics)
	int r = snprintf(b.ptr, 5, "hello");
	if (r != 5) __assert(__FILE__.ptr, "cabi snprintf truncation ret".ptr, __LINE__);
	if (strncmp(b.ptr, "hell", 5) != 0) __assert(__FILE__.ptr, "cabi snprintf truncation buf".ptr, __LINE__);

	// C-ABI sprintf: unbounded write, int + string
	r = sprintf(b.ptr, "%d-%s", 42, x);
	if (r != 4) __assert(__FILE__.ptr, "cabi sprintf ret".ptr, __LINE__);
	if (strncmp(b.ptr, "42-x", 5) != 0) __assert(__FILE__.ptr, "cabi sprintf buf".ptr, __LINE__);

	// C-ABI snprintf with a full-size buffer: string + int
	r = snprintf(b.ptr, b.length, "%s=%d", k, 7);
	if (r != 3) __assert(__FILE__.ptr, "cabi snprintf full ret".ptr, __LINE__);
	if (strncmp(b.ptr, "k=7", 4) != 0) __assert(__FILE__.ptr, "cabi snprintf full buf".ptr, __LINE__);

	// C-ABI vsnprintf via the va_list forwarder
	r = call_cabi_vsnprintf(b.ptr, b.length, "%d/%s", 1, a);
	if (r != 3) __assert(__FILE__.ptr, "cabi vsnprintf ret".ptr, __LINE__);
	if (strncmp(b.ptr, "1/a", 4) != 0) __assert(__FILE__.ptr, "cabi vsnprintf buf".ptr, __LINE__);

	// C-ABI vsprintf via the va_list forwarder
	r = call_cabi_vsprintf(b.ptr, "%s%d", v, 2);
	if (r != 2) __assert(__FILE__.ptr, "cabi vsprintf ret".ptr, __LINE__);
	if (strncmp(b.ptr, "v2", 3) != 0) __assert(__FILE__.ptr, "cabi vsprintf buf".ptr, __LINE__);

	printf("stdio_cabi_printf: all checks passed\n");
}

// scratch buffer for the GP-boundary forwarder below, whose named arguments
// must all be floating-point (so no GP register is consumed by named args)
__gshared char[64] g_fmt_buf;

// va_list register-save boundary forwarders. On AArch64 a forwarded va_list
// starts at __gr_offs == -64 when no named argument used a GP register, and at
// __vr_offs == -128 when no named argument used a VR register; both are valid
// first slots that the register-save guards must accept (stdarg.d). These pass
// on every arch and discriminate the guard fix on AArch64.
@nogc
extern(C) int call_cabi_vsprintf_gpboundary(double d, ...)
{
	va_list va;
	va_start(va, d);
	const int r = vsprintf(g_fmt_buf.ptr, "%d", va);
	va_end(va);
	return r;
}

@nogc
extern(C) int call_cabi_vsprintf_vrboundary(char* buf, const char* fmt, ...)
{
	va_list va;
	va_start(va, fmt);
	const int r = vsprintf(buf, fmt, va);
	va_end(va);
	return r;
}

// AArch64 stacked-argument forwarder: eight named doubles exhaust the VR
// registers, so the variadic doubles arrive in 8-byte stack slots and the
// stack cursor must advance by 8 per double, not by the 16-byte SIMD
// save-slot size (stdarg.d). Bounded output: a misread garbage double must
// not overflow the scratch buffer. Passes on every arch, discriminates the
// stack-advance fix on AArch64.
@nogc
extern(C) int call_cabi_vsprintf_stacked(double d0, double d1, double d2, double d3,
	double d4, double d5, double d6, double d7, ...)
{
	va_list va;
	va_start(va, d7);
	const int r = vsnprintf(g_fmt_buf.ptr, g_fmt_buf.length, "%.0f %.0f", va);
	va_end(va);
	return r;
}

@nogc
extern (C) void test_stdio_fmt_fixes() {
	char[64] b;
	const char* s = "abcdef";
	int r;
	int i;

	// %hhd sign-extends: D's char is unsigned, the signed branch must use byte
	r = snprintf(b.ptr, b.length, "%hhd", -1);
	if (r != 2 || strncmp(b.ptr, "-1", 3) != 0) __assert(__FILE__.ptr, "hhd -1".ptr, __LINE__);
	r = snprintf(b.ptr, b.length, "%hhd", -128);
	if (r != 4 || strncmp(b.ptr, "-128", 5) != 0) __assert(__FILE__.ptr, "hhd -128".ptr, __LINE__);

	// integer precision applies with left alignment: "%-8.3d" -> "001     "
	r = snprintf(b.ptr, b.length, "%-8.3d", 1);
	if (r != 8 || strncmp(b.ptr, "001     ", 9) != 0) __assert(__FILE__.ptr, "left precision".ptr, __LINE__);

	// padding is not limited to the 32-byte conversion buffer
	r = snprintf(b.ptr, b.length, "%.40d", 1);
	if (r != 40) __assert(__FILE__.ptr, "prec40 ret".ptr, __LINE__);
	for (i = 0; i < 39; i++)
		if (b[i] != '0') __assert(__FILE__.ptr, "prec40 zeros".ptr, __LINE__);
	if (b[39] != '1' || b[40] != 0) __assert(__FILE__.ptr, "prec40 digit".ptr, __LINE__);

	// "%040d" pads to width 40 total: sign + 38 zeros + digit
	r = snprintf(b.ptr, b.length, "%040d", -1);
	if (r != 40 || b[0] != '-') __assert(__FILE__.ptr, "zeropad40 sign".ptr, __LINE__);
	for (i = 1; i < 39; i++)
		if (b[i] != '0') __assert(__FILE__.ptr, "zeropad40 zeros".ptr, __LINE__);
	if (b[39] != '1' || b[40] != 0) __assert(__FILE__.ptr, "zeropad40 digit".ptr, __LINE__);

	// negative dynamic precision is taken as if the precision were omitted
	r = snprintf(b.ptr, b.length, "%.*s", -1, s);
	if (r != 6 || strncmp(b.ptr, "abcdef", 7) != 0) __assert(__FILE__.ptr, "negative precision".ptr, __LINE__);

	// ...and for integers too: value 0 still prints "0", and the '0' flag
	// survives (it is only ignored when a precision is actually specified)
	r = snprintf(b.ptr, b.length, "%.*d", -1, 0);
	if (r != 1 || strncmp(b.ptr, "0", 2) != 0) __assert(__FILE__.ptr, "neg prec int zero".ptr, __LINE__);
	r = snprintf(b.ptr, b.length, "%.*d", -1, 42);
	if (r != 2 || strncmp(b.ptr, "42", 3) != 0) __assert(__FILE__.ptr, "neg prec int".ptr, __LINE__);
	r = snprintf(b.ptr, b.length, "%05.*d", -1, 42);
	if (r != 5 || strncmp(b.ptr, "00042", 6) != 0) __assert(__FILE__.ptr, "neg prec zeropad".ptr, __LINE__);
	r = snprintf(b.ptr, b.length, "%05.*d", 3, 42);
	if (r != 5 || strncmp(b.ptr, "  042", 6) != 0) __assert(__FILE__.ptr, "prec ignores zeropad".ptr, __LINE__);

	// octal alternate form: the leading zero counts toward precision and is
	// emitted even for zero with zero precision
	r = snprintf(b.ptr, b.length, "%#-8.3o", 15u);
	if (r != 8 || strncmp(b.ptr, "017     ", 9) != 0) __assert(__FILE__.ptr, "octal hash precision".ptr, __LINE__);
	r = snprintf(b.ptr, b.length, "%#.0o", 0u);
	if (r != 1 || strncmp(b.ptr, "0", 2) != 0) __assert(__FILE__.ptr, "octal hash zero".ptr, __LINE__);
	r = snprintf(b.ptr, b.length, "%#08o", 15u);
	if (r != 8 || strncmp(b.ptr, "00000017", 9) != 0) __assert(__FILE__.ptr, "octal hash zeropad".ptr, __LINE__);

	// width is a minimum: significant digits are never discarded to fit a prefix
	r = snprintf(b.ptr, b.length, "%#2x", 255u);
	if (r != 4 || strncmp(b.ptr, "0xff", 5) != 0) __assert(__FILE__.ptr, "hash never truncates".ptr, __LINE__);

	// high float precision: pow10 stays in bounds and the full length is kept
	r = snprintf(b.ptr, b.length, "%.42f", 1.0);
	if (r != 44 || b[0] != '1' || b[1] != '.') __assert(__FILE__.ptr, "float prec42 head".ptr, __LINE__);
	for (i = 2; i < 44; i++)
		if (b[i] != '0') __assert(__FILE__.ptr, "float prec42 zeros".ptr, __LINE__);
	if (b[44] != 0) __assert(__FILE__.ptr, "float prec42 term".ptr, __LINE__);

	// va_list forwarding across the register-save boundaries (AArch64)
	r = call_cabi_vsprintf_gpboundary(0.5, 42);
	if (r != 2 || strncmp(g_fmt_buf.ptr, "42", 3) != 0) __assert(__FILE__.ptr, "va_list GP boundary".ptr, __LINE__);
	r = call_cabi_vsprintf_vrboundary(b.ptr, "%.1f", 1.5);
	if (r != 3 || strncmp(b.ptr, "1.5", 4) != 0) __assert(__FILE__.ptr, "va_list VR boundary".ptr, __LINE__);

	// stacked doubles are read 8 bytes apart, not 16 (AArch64 stack slots)
	r = call_cabi_vsprintf_stacked(1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0);
	if (r != 4 || strncmp(g_fmt_buf.ptr, "9 10", 5) != 0) __assert(__FILE__.ptr, "stacked doubles".ptr, __LINE__);

	printf("stdio_fmt_fixes: all checks passed\n");
}
