import stdio.printf;
import string : strcpy, strlen, strncmp, strcmp, memchr, strspn, strcat, strrchr, strstr, strdup;
import ctype : toupper;

// `assert` is a D keyword, so module exit.assert cannot be imported;
// declared here like in the other test files
@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

// strdup returns malloc'd memory; declared here like in test_malloc.d
@nogc extern(C) void free(void* ptr);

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

@nogc
extern (C) void test_strcmp_memchr_strspn() {
	// strcmp: real byte-wise comparison (was a stub returning 0)
	if (strcmp("abc", "abc") != 0) __assert(__FILE__.ptr, "strcmp equal".ptr, __LINE__);
	if (strcmp("abc", "abd") >= 0) __assert(__FILE__.ptr, "strcmp abc<abd".ptr, __LINE__);
	if (strcmp("abd", "abc") <= 0) __assert(__FILE__.ptr, "strcmp abd>abc".ptr, __LINE__);
	if (strcmp("ab", "abc") >= 0) __assert(__FILE__.ptr, "strcmp ab<abc (prefix)".ptr, __LINE__);
	if (strcmp("", "") != 0) __assert(__FILE__.ptr, "strcmp empty".ptr, __LINE__);
	if (strcmp("a", "") <= 0) __assert(__FILE__.ptr, "strcmp a>empty".ptr, __LINE__);

	// memchr: first occurrence within n bytes, null when absent (was a stub)
	const char* hay = "hello";
	const void* p = memchr(hay, 'l', 5);
	if (p != cast(const void*)(hay + 2)) __assert(__FILE__.ptr, "memchr finds 'l' at offset 2".ptr, __LINE__);
	if (memchr(hay, 'l', 2) !is null) __assert(__FILE__.ptr, "memchr n=2 must not see offset 2".ptr, __LINE__);
	if (memchr(hay, 'z', 5) !is null) __assert(__FILE__.ptr, "memchr absent -> null".ptr, __LINE__);

	// strspn: length of the initial segment of s1 made of chars from s2 (was a stub)
	if (strspn("abc123", "abc") != 3) __assert(__FILE__.ptr, "strspn abc123/abc -> 3".ptr, __LINE__);
	if (strspn("hello", "he") != 2) __assert(__FILE__.ptr, "strspn hello/he -> 2".ptr, __LINE__);
	if (strspn("abc", "") != 0) __assert(__FILE__.ptr, "strspn empty accept -> 0".ptr, __LINE__);
	if (strspn("", "abc") != 0) __assert(__FILE__.ptr, "strspn empty s1 -> 0".ptr, __LINE__);

	printf("strcmp/memchr/strspn ok (strcmp(abc,abd)=%d)\n", strcmp("abc", "abd"));
}

@nogc
extern (C) void test_string_helpers() {
	// strcat: appends s2 to s1 and returns s1
	char[32] buf;
	strcpy(buf.ptr, "foo");
	char* cat = strcat(buf.ptr, "bar");
	if (cat != buf.ptr) __assert(__FILE__.ptr, "strcat returns s1".ptr, __LINE__);
	if (strcmp(buf.ptr, "foobar") != 0) __assert(__FILE__.ptr, "strcat foobar".ptr, __LINE__);
	if (strlen(buf.ptr) != 6) __assert(__FILE__.ptr, "strcat length".ptr, __LINE__);
	// strcat onto an empty destination
	char[8] empty;
	empty[0] = '\0';
	strcat(empty.ptr, "x");
	if (strcmp(empty.ptr, "x") != 0) __assert(__FILE__.ptr, "strcat empty dst".ptr, __LINE__);

	// strrchr: last occurrence, absent char, c==0 finds the terminating NUL
	const char* s = "hello world";
	if (strrchr(s, 'l') != s + 9) __assert(__FILE__.ptr, "strrchr last l".ptr, __LINE__);
	if (strrchr(s, 'h') != s) __assert(__FILE__.ptr, "strrchr first char".ptr, __LINE__);
	if (strrchr(s, 'z') !is null) __assert(__FILE__.ptr, "strrchr absent".ptr, __LINE__);
	if (strrchr(s, 0) != s + 11) __assert(__FILE__.ptr, "strrchr NUL".ptr, __LINE__);

	// strstr: found, absent, empty needle matches at the haystack
	if (strstr(s, "world") != s + 6) __assert(__FILE__.ptr, "strstr world".ptr, __LINE__);
	if (strstr(s, "lo wo") != s + 3) __assert(__FILE__.ptr, "strstr lo wo".ptr, __LINE__);
	if (strstr(s, "xyz") !is null) __assert(__FILE__.ptr, "strstr absent".ptr, __LINE__);
	if (strstr(s, "") != s) __assert(__FILE__.ptr, "strstr empty needle".ptr, __LINE__);

	// strdup: independent mutable copy, original untouched, freeable
	char* dup = strdup(s);
	if (dup is null) __assert(__FILE__.ptr, "strdup null".ptr, __LINE__);
	if (dup == s) __assert(__FILE__.ptr, "strdup must not alias".ptr, __LINE__);
	if (strcmp(dup, s) != 0) __assert(__FILE__.ptr, "strdup content".ptr, __LINE__);
	dup[0] = 'J';
	if (strcmp(dup, "Jello world") != 0) __assert(__FILE__.ptr, "strdup mutable copy".ptr, __LINE__);
	if (strcmp(s, "hello world") != 0) __assert(__FILE__.ptr, "strdup original unchanged".ptr, __LINE__);
	free(dup);

	// toupper: lowercase mapped, everything else passes through (incl. EOF)
	if (toupper('a') != 'A') __assert(__FILE__.ptr, "toupper a".ptr, __LINE__);
	if (toupper('z') != 'Z') __assert(__FILE__.ptr, "toupper z".ptr, __LINE__);
	if (toupper('A') != 'A') __assert(__FILE__.ptr, "toupper A".ptr, __LINE__);
	if (toupper('0') != '0') __assert(__FILE__.ptr, "toupper digit".ptr, __LINE__);
	if (toupper(-1) != -1) __assert(__FILE__.ptr, "toupper EOF".ptr, __LINE__);

	printf("strcat/strrchr/strstr/strdup/toupper ok\n");
}
