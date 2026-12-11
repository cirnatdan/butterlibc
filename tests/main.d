import stdio.printf;

extern(C) @nogc nothrow void test_prng();

@nogc
extern (C) void main() {
	printf("Running tests\n");

	test_prng();

	return;
}
