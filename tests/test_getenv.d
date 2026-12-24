import stdio.printf;
import string : strlen;

extern(C) @nogc nothrow char* getenv(scope const char* name);

// `assert` is a D keyword, so module exit.assert cannot be imported;
// declared here like in the other test files
@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

@nogc
extern (C) void test_getenv() {
	// PATH is set in any sane environment, including the test runner's
	const char* path = getenv("PATH");
	if (path is null)
		__assert(__FILE__.ptr, "getenv(\"PATH\") non-null".ptr, __LINE__);

	// a name that is definitely not in the environment
	if (getenv("BUTTERLIBC_DEFINITELY_NOT_SET_12345") !is null)
		__assert(__FILE__.ptr, "getenv(unset var) null".ptr, __LINE__);

	// a strict prefix of the unset name must not match either
	if (getenv("BUTTERLIBC_DEFINITELY_NOT_SET_1234") !is null)
		__assert(__FILE__.ptr, "getenv(prefix of unset var) null".ptr, __LINE__);

	printf("getenv ok (PATH length %d)\n", cast(int)strlen(path));
}
