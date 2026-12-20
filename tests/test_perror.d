import stdio.printf;
import errno : errno, ENOENT, EINVAL, __errno_location;
import string : strerror;
import stdlib.perror : perror;

// `assert` is a D keyword, so module exit.assert cannot be imported;
// declared here like in the other test files
@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

@nogc nothrow private bool streq(const char* a, const char* b)
{
	size_t i = 0;
	while (a[i] != '\0' && a[i] == b[i]) i++;
	return a[i] == b[i];
}

extern (C) void test_perror() {
	// strerror: a known errno yields its message (ENOENT contains
	// "No such file"), an unknown one yields "Unknown error N".
	char* msg = strerror(ENOENT);
	bool ok = msg !is null && streq(msg, "No such file or directory");
	if (!ok) __assert(__FILE__.ptr, "strerror(ENOENT) == \"No such file or directory\"".ptr, __LINE__);
	msg = strerror(9999);
	ok = msg !is null && streq(msg, "Unknown error 9999");
	if (!ok) __assert(__FILE__.ptr, "strerror(9999) == \"Unknown error 9999\"".ptr, __LINE__);

	// perror: set errno to a known value and call it (smoke; the message
	// goes to stderr, which we cannot capture in-process). errno must be
	// left unchanged, for both a real prefix and a null/empty prefix.
	*__errno_location() = ENOENT;
	perror("test_perror");
	ok = errno == ENOENT;
	if (!ok) __assert(__FILE__.ptr, "perror(\"test_perror\") leaves errno unchanged".ptr, __LINE__);

	*__errno_location() = EINVAL;
	perror(null);
	perror("");
	ok = errno == EINVAL;
	if (!ok) __assert(__FILE__.ptr, "perror(null)/perror(\"\") leave errno unchanged".ptr, __LINE__);

	printf("perror ok (strerror(ENOENT)=\"%s\", strerror(9999)=\"%s\")\n", strerror(ENOENT), strerror(9999));
}
