import stdio.printf;
import errno : errno, EBADF;

extern(C) @nogc nothrow int* __errno_location();

@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

@nogc
extern (C) void test_errno() {
	// __errno_location: musl/glibc code expects it to return &errno
	int* p = __errno_location();
	bool ok = p !is null;
	if (!ok) __assert(__FILE__.ptr, "__errno_location() !is null".ptr, __LINE__);
	*p = EBADF;
	ok = *__errno_location() == EBADF && errno == EBADF && __errno_location() is p;
	if (!ok) __assert(__FILE__.ptr, "errno via __errno_location round-trips".ptr, __LINE__);
	printf("__errno_location errno=%d EBADF=%d\n", errno, EBADF);
}
