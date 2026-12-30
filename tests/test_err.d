import stdio.printf;
import stdarg;
import errno : ENOENT, __errno_location;
import stdlib.progname : getprogname, setprogname;
import stdlib.err : err, errx, verr, verrx, warn, warnx, vwarn, vwarnx;

// `assert` is a D keyword, so module exit.assert cannot be imported;
// declared here like in the other test files
@nogc nothrow extern(C) void __assert(const char* file, const char* expr, uint line);

@nogc nothrow private bool streq(const char* a, const char* b)
{
	size_t i = 0;
	while (a[i] != '\0' && a[i] == b[i]) i++;
	return a[i] == b[i];
}

// Smoke wrappers so the va_list variants are exercised too; their output
// goes to stderr, which cannot be captured in-process (same limitation as
// test_perror). extern(C) because D-linkage `...` is a typesafe variadic,
// which -betterC does not provide.
extern(C) @nogc nothrow private void call_vwarnx(const char* fmt, ...)
{
	va_list ap;
	va_start(ap, fmt);
	vwarnx(fmt, ap);
	va_end(ap);
}

extern(C) @nogc nothrow private void call_vwarn(const char* fmt, ...)
{
	va_list ap;
	va_start(ap, fmt);
	vwarn(fmt, ap);
	va_end(ap);
}

@nogc extern (C) void test_err() {
	// Startup path: tests.exe starts via butterlibc's crt0, so __init_tls
	// stored argv[0] ("./tests.exe") and getprogname() lazily derives its
	// basename.
	const char* prog = getprogname();
	if (prog is null)
		__assert(__FILE__.ptr, "getprogname() non-null".ptr, __LINE__);
	if (!streq(prog, "tests.exe"))
		__assert(__FILE__.ptr, "getprogname() == \"tests.exe\" (argv[0] basename)".ptr, __LINE__);

	// setprogname overrides the name; null restores the argv[0] default.
	setprogname("myprog");
	if (!streq(getprogname(), "myprog"))
		__assert(__FILE__.ptr, "setprogname(\"myprog\") -> getprogname() == \"myprog\"".ptr, __LINE__);
	setprogname(null);
	if (!streq(getprogname(), "tests.exe"))
		__assert(__FILE__.ptr, "setprogname(null) restores the argv[0] basename".ptr, __LINE__);

	// err/errx/verr/verrx terminate the process, so they cannot be called
	// in-process; take their addresses so all eight symbols must resolve
	// at link time.
	if (&err is null || &errx is null || &verr is null || &verrx is null)
		__assert(__FILE__.ptr, "err/errx/verr/verrx link".ptr, __LINE__);

	// warn/warnx smoke: the messages go to stderr (not capturable
	// in-process). errno is set to a known value so warn prints a known
	// strerror(3) message.
	*__errno_location() = ENOENT;
	warnx("test %d", 42);
	warn("test %d", 42);
	call_vwarnx("test %d", 42);
	call_vwarn("test %d", 42);

	printf("err ok (progname=\"%s\")\n", getprogname());
}
