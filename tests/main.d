import stdio.printf;

extern(C) @nogc nothrow void test_prng();
extern(C) @nogc nothrow void test_stdio_bounds();
extern(C) @nogc nothrow void test_strcpy();
extern(C) @nogc nothrow void test_strncmp();
extern(C) @nogc nothrow void test_strcmp_memchr_strspn();
extern(C) @nogc nothrow void test_string_helpers();
extern(C) @nogc nothrow void test_string_misc();
extern(C) @nogc nothrow void test_read();
extern(C) @nogc nothrow void test_stdio_streams();
extern(C) @nogc nothrow void test_stdio_seek();
extern(C) @nogc nothrow void test_stdio_cabi_printf();
extern(C) @nogc nothrow void test_stdio_fmt_fixes();
extern(C) @nogc nothrow void test_errno();
extern(C) @nogc nothrow void test_strtoimax();
extern(C) @nogc nothrow void test_malloc();
extern(C) @nogc nothrow void test_atoi();
extern(C) @nogc nothrow void test_abort();
extern(C) @nogc nothrow void test_perror();
extern(C) @nogc nothrow void test_qsort();
extern(C) @nogc nothrow void test_wctomb();
extern(C) @nogc nothrow void test_getenv();
extern(C) @nogc nothrow void test_getopt();
extern(C) @nogc nothrow void test_stat();
extern(C) @nogc nothrow void test_getcwd();
extern(C) @nogc nothrow void test_dirent();
extern(C) @nogc nothrow void test_err();

@nogc
extern (C) void main() {
	printf("Running tests\n");

	test_prng();
	test_stdio_bounds();
	test_strcpy();
	test_strncmp();
	test_strcmp_memchr_strspn();
	test_string_helpers();
	test_string_misc();
	test_read();
	test_stdio_streams();
	test_stdio_seek();
	test_stdio_cabi_printf();
	test_stdio_fmt_fixes();
	test_errno();
	test_strtoimax();
	test_malloc();
	test_atoi();
	test_abort();
	test_perror();
	test_qsort();
	test_wctomb();
	test_getenv();
	test_getopt();
	test_stat();
	test_getcwd();
	test_dirent();
	test_err();

	return;
}
