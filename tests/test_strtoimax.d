import stdio.printf;
import errno : errno, ERANGE, EINVAL;
import stdint : intmax_t, uintmax_t, INTMAX_MAX, INTMAX_MIN, UINTMAX_MAX;

extern(C) @nogc nothrow intmax_t strtoimax(const char* nptr, char** endptr, int base);
extern(C) @nogc nothrow uintmax_t strtoumax(const char* nptr, char** endptr, int base);

@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

@nogc
extern (C) void test_strtoimax() {
	char* end;
	bool ok;

	intmax_t v = strtoimax("42".ptr, &end, 10);
	ok = v == 42 && *end == '\0';
	if (!ok) __assert(__FILE__.ptr, "\"42\" base 10 -> 42".ptr, __LINE__);

	v = strtoimax("  -17".ptr, &end, 10);
	ok = v == -17 && *end == '\0';
	if (!ok) __assert(__FILE__.ptr, "\"  -17\" base 10 -> -17".ptr, __LINE__);

	v = strtoimax("0x1f".ptr, &end, 0);
	ok = v == 31 && *end == '\0';
	if (!ok) __assert(__FILE__.ptr, "\"0x1f\" base 0 -> 31".ptr, __LINE__);

	const char* zz = "zz".ptr;
	errno = 0;
	v = strtoimax(zz, &end, 10);
	ok = v == 0 && end is zz && errno == 0;
	if (!ok) __assert(__FILE__.ptr, "\"zz\" base 10 -> 0, endptr==nptr".ptr, __LINE__);

	errno = 0;
	v = strtoimax("99999999999999999999999".ptr, &end, 10);
	ok = v == INTMAX_MAX && errno == ERANGE;
	if (!ok) __assert(__FILE__.ptr, "overflow -> INTMAX_MAX + ERANGE".ptr, __LINE__);

	errno = 0;
	v = strtoimax("-99999999999999999999999".ptr, &end, 10);
	ok = v == INTMAX_MIN && errno == ERANGE;
	if (!ok) __assert(__FILE__.ptr, "neg overflow -> INTMAX_MIN + ERANGE".ptr, __LINE__);

	const char* s42 = "42".ptr;
	errno = 0;
	v = strtoimax(s42, &end, 1);
	ok = v == 0 && errno == EINVAL && end is s42;
	if (!ok) __assert(__FILE__.ptr, "base 1 -> 0 + EINVAL, endptr==nptr".ptr, __LINE__);

	uintmax_t u = strtoumax("0x1f".ptr, &end, 0);
	ok = u == 31 && *end == '\0';
	if (!ok) __assert(__FILE__.ptr, "strtoumax \"0x1f\" base 0 -> 31".ptr, __LINE__);

	u = strtoumax("18446744073709551615".ptr, &end, 10);
	ok = u == UINTMAX_MAX && *end == '\0';
	if (!ok) __assert(__FILE__.ptr, "strtoumax UINTMAX_MAX decimal".ptr, __LINE__);

	errno = 0;
	u = strtoumax("99999999999999999999999".ptr, &end, 10);
	ok = u == UINTMAX_MAX && errno == ERANGE;
	if (!ok) __assert(__FILE__.ptr, "strtoumax overflow -> UINTMAX_MAX + ERANGE".ptr, __LINE__);

	u = strtoumax("-1".ptr, &end, 10);
	ok = u == UINTMAX_MAX && *end == '\0';
	if (!ok) __assert(__FILE__.ptr, "strtoumax \"-1\" wraps to UINTMAX_MAX".ptr, __LINE__);

	printf("strtoimax/strtoumax ok (v=%d errno=%d u=%d)\n", cast(int)v, errno, cast(int)u);
}
