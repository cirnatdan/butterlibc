import stdio.printf;

extern(C) @nogc nothrow int atoi(scope const char* nptr);
extern(C) @nogc nothrow long atol(scope const char* nptr);

@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

@nogc
extern (C) void test_atoi() {
	int v = atoi("42".ptr);
	if (v != 42) __assert(__FILE__.ptr, "\"42\" -> 42".ptr, __LINE__);

	v = atoi("  -17".ptr);
	if (v != -17) __assert(__FILE__.ptr, "\"  -17\" -> -17".ptr, __LINE__);

	v = atoi("0x10".ptr);
	if (v != 0) __assert(__FILE__.ptr, "\"0x10\" -> 0".ptr, __LINE__);

	v = atoi("".ptr);
	if (v != 0) __assert(__FILE__.ptr, "\"\" -> 0".ptr, __LINE__);

	v = atoi("123abc".ptr);
	if (v != 123) __assert(__FILE__.ptr, "\"123abc\" -> 123".ptr, __LINE__);

	long l = atol("  -17".ptr);
	if (l != -17) __assert(__FILE__.ptr, "atol \"  -17\" -> -17".ptr, __LINE__);

	printf("atoi/atol ok (atoi=%d atol=%d)\n", v, cast(int)l);
}
