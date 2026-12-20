import stdio.printf;

extern(C) noreturn abort();

@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

@nogc
extern (C) void test_abort() {
	// Do NOT call abort() in-process: it would kill the test runner.
	// Only verify that the symbol links and resolves.
	auto p = &abort;
	if (p is null) __assert(__FILE__.ptr, "&abort !is null".ptr, __LINE__);

	printf("abort ok (symbol linked)\n");
}
