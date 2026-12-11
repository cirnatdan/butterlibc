import stdio.printf;

@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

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
