import prng.rand;
import stdio.printf;

extern(C) void test_varargs() {}
@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

@nogc
extern (C) void main() {
	printf("Running tests\n");

	srand(10);
	int expected = 225495755;
	int random = rand();

	// Print the random number digit by digit
	int original_random = random;
	int lastdigit = 0;
	char digit_char;
	
	if (random == 0) {
		printf("0\n");
	} else {
		do {
			lastdigit = random % 10;
			digit_char = cast(char)(lastdigit + '0');
			printf("%c", digit_char);
			random = random / 10;
		} while (random);
		printf("\n");
	}

	// Test if the generated random number is smaller than expected
	if (original_random < expected) {
		printf("smaller\n");
	}

	// Print the expected value for comparison
	printf("Expected: %d\n", expected);
	printf("Generated: %d\n", original_random);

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

	return;
}
