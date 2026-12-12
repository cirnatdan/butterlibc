import stdio.printf;
import errno : errno, EBADF;

alias long ssize_t;

extern(C) @nogc nothrow ssize_t read(int fd, void* buf, size_t count);

@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

@nogc
extern (C) void test_read() {
	// read on a bad fd: must return -1 and set errno to EBADF
	char[16] buf;
	ssize_t r = read(-1, buf.ptr, buf.length);
	bool ok = r == -1 && errno == EBADF;
	if (!ok) __assert(__FILE__.ptr, "read(-1) must fail with EBADF".ptr, __LINE__);
	printf("read(-1) ret=%d errno=%d EBADF=%d\n", cast(int)r, errno, EBADF);
}
