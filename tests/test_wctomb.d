import stdio.printf;
import errno : errno, EILSEQ;

// wctomb is implemented in stdlib/wctomb.d (declared in stdlib/package.d);
// wchar_t is dchar (uint) on Linux.
extern(C) @nogc nothrow int wctomb(char* s, uint wc);

@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

@nogc
extern (C) void test_wctomb() {
	char[8] buf;
	// ASCII still converts: 1 byte, no error
	int l = wctomb(buf.ptr, 'A');
	bool ok = l == 1 && buf[0] == 'A';
	// U+0100 must fail with EILSEQ (MB_CUR_MAX == 1), not silently write NUL
	errno = 0;
	l = wctomb(buf.ptr, 0x100);
	if (!(l == -1 && errno == EILSEQ)) ok = false;
	if (!ok) __assert(__FILE__.ptr, "wctomb check".ptr, __LINE__);
	printf("wctomb: ASCII ok, U+0100 -> ret=%d errno=%d\n", l, cast(int)errno);
}
