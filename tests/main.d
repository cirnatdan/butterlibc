import stdio.printf;

extern(C) @nogc nothrow void test_prng();
extern(C) @nogc nothrow void test_stdio_bounds();
extern(C) @nogc nothrow void test_strcpy();
extern(C) @nogc nothrow void test_read();
extern(C) @nogc nothrow void test_stdio_streams();

@nogc
extern (C) void main() {
	printf("Running tests\n");

	test_prng();
	test_stdio_bounds();
	test_strcpy();
	test_read();
	test_stdio_streams();

	return;
}
