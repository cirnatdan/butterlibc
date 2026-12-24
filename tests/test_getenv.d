import stdio.printf;
import string : strncmp;

extern(C) @nogc nothrow char* getenv(scope const char* name);

extern (C):
// Defined in tls.d; __init_tls points it at envp on the initial stack.
extern __gshared char** environ;

// `assert` is a D keyword, so module exit.assert cannot be imported;
// declared here like in the other test files
@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

@nogc
extern (C) void test_getenv() {
	// Startup path: __init_tls pointed environ at the real envp. The Makefile
	// runs this binary with BUTTERLIBC_TEST_ENV=set in its environment.
	if (environ is null)
		__assert(__FILE__.ptr, "environ non-null after __init_tls".ptr, __LINE__);
	const char* startup = getenv("BUTTERLIBC_TEST_ENV");
	if (startup is null || strncmp(startup, "set", 4) != 0)
		__assert(__FILE__.ptr, "getenv(BUTTERLIBC_TEST_ENV) == \"set\"".ptr, __LINE__);

	// Lookup semantics: swap in a controlled fixture array, then restore.
	char*[5] fixture;
	fixture[0] = cast(char*)"BUTTERLIBC_TEST_A=hello";
	fixture[1] = cast(char*)"BUTTERLIBC_TEST_AB=world";
	fixture[2] = cast(char*)"BUTTERLIBC_TEST_EQ=a=b";
	fixture[3] = cast(char*)"BUTTERLIBC_TEST_EMPTY=";
	fixture[4] = null;
	char** saved = environ;
	environ = fixture.ptr;

	const char* a      = getenv("BUTTERLIBC_TEST_A");
	const char* ab     = getenv("BUTTERLIBC_TEST_AB");
	const char* eq     = getenv("BUTTERLIBC_TEST_EQ");
	const char* empty  = getenv("BUTTERLIBC_TEST_EMPTY");
	const char* unset  = getenv("BUTTERLIBC_TEST_UNSET");
	const char* withEq = getenv("BUTTERLIBC_TEST_A=x");

	environ = saved;

	// exact "name=" prefix match; "_A" must not match the "_AB" entry
	if (a is null || strncmp(a, "hello", 6) != 0)
		__assert(__FILE__.ptr, "getenv A -> \"hello\"".ptr, __LINE__);
	if (ab is null || strncmp(ab, "world", 6) != 0)
		__assert(__FILE__.ptr, "getenv AB -> \"world\" (no prefix match)".ptr, __LINE__);
	// the value may itself contain '='
	if (eq is null || strncmp(eq, "a=b", 4) != 0)
		__assert(__FILE__.ptr, "getenv EQ -> \"a=b\" (value may contain =)".ptr, __LINE__);
	// empty value returns a pointer to the NUL terminator
	if (empty is null || empty[0] != '\0')
		__assert(__FILE__.ptr, "getenv EMPTY -> \"\"".ptr, __LINE__);
	if (unset !is null)
		__assert(__FILE__.ptr, "getenv unset name -> null".ptr, __LINE__);
	// a name containing '=' is rejected, not matched against a value
	if (withEq !is null)
		__assert(__FILE__.ptr, "getenv name containing '=' -> null".ptr, __LINE__);

	printf("getenv ok (real env: BUTTERLIBC_TEST_ENV=%s, fixture: A=%s EQ=%s)\n", startup, a, eq);
}
