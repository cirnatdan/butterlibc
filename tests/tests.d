import prng.rand;
import stdio.printf;

extern(C) void test_varargs() {}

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
	char[64] b;
	int r = snprintf_(b.ptr, b.length, "[%5.3s][%-5.2s][%.0s][%s]", s, s, s, s);
	printf("bounded %%s ret=%d out=%s\n", r, b.ptr);

	return;
}
