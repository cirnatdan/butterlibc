import stdio.printf;

extern(C) @nogc nothrow void test_prng();
extern(C) @nogc nothrow void test_stdio_bounds();
extern(C) @nogc nothrow void test_strcpy();

@nogc
extern (C) void main() {
	printf("Running tests\n");

	test_prng();
	test_stdio_bounds();
	test_strcpy();

	return;
}
