import stdio.printf;

extern(C) @nogc nothrow char* strcpy(char* s1, const char* s2);
extern(C) @nogc nothrow size_t strlen(const char* s);
extern(C) @nogc nothrow int strncmp(const char* s1, const char* s2, size_t n);

@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

@nogc
extern (C) void test_strcpy() {
	// strcpy: copies and NUL-terminates
	char[32] dst;
	strcpy(dst.ptr, "hello butterlibc");
	const char* exp = "hello butterlibc";
	bool ok = strlen(dst.ptr) == 16;
	for (size_t i = 0; i <= 16; i++)
		if (dst[i] != exp[i]) { ok = false; break; }
	if (!ok) __assert(__FILE__.ptr, "strcpy check".ptr, __LINE__);
	printf("strcpy out=%s len=%d\n", dst.ptr, cast(int)strlen(dst.ptr));
}

@nogc
extern (C) void test_strncmp() {
	// equal strings, n larger than both: compares up to NUL, returns 0
	if (strncmp("hello", "hello", 100) != 0) __assert(__FILE__.ptr, "strncmp equal, n>len".ptr, __LINE__);
	// difference at byte 2 (index 1): sign follows the differing bytes
	if (strncmp("abc", "axc", 3) >= 0) __assert(__FILE__.ptr, "strncmp abc<axc".ptr, __LINE__);
	if (strncmp("axc", "abc", 3) <= 0) __assert(__FILE__.ptr, "strncmp axc>abc".ptr, __LINE__);
	// n=0 compares nothing, always 0
	if (strncmp("abc", "xyz", 0) != 0) __assert(__FILE__.ptr, "strncmp n=0".ptr, __LINE__);
	// NUL stops the comparison even when n is larger: "ab" < "abc"
	if (strncmp("ab", "abc", 3) >= 0) __assert(__FILE__.ptr, "strncmp ab<abc".ptr, __LINE__);
	if (strncmp("abc", "ab", 3) <= 0) __assert(__FILE__.ptr, "strncmp abc>ab".ptr, __LINE__);
	// n cuts the comparison before the difference (differs at index 2)
	if (strncmp("abc", "abd", 2) != 0) __assert(__FILE__.ptr, "strncmp n=2 prefix".ptr, __LINE__);
	if (strncmp("abc", "abd", 3) >= 0) __assert(__FILE__.ptr, "strncmp abc<abd".ptr, __LINE__);
	// empty strings
	if (strncmp("", "", 5) != 0) __assert(__FILE__.ptr, "strncmp empty".ptr, __LINE__);
	printf("strncmp abc-vs-axc n=3 -> %d\n", strncmp("abc", "axc", 3));
}
