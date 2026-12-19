import stdio.printf;
import errno : errno, ENOMEM;

extern(C) @nogc nothrow void* malloc(size_t size);
extern(C) @nogc nothrow void* calloc(size_t nmemb, size_t size);
extern(C) @nogc nothrow void* realloc(void* ptr, size_t size);
extern(C) @nogc nothrow void free(void* ptr);

@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

@nogc
extern (C) void test_malloc() {
	// free + re-malloc reuse: first-fit hands back the just-freed block
	// (run first, while the free list only holds the top block)
	void* p1 = malloc(500);
	if (p1 is null) __assert(__FILE__.ptr, "malloc(500) returned null".ptr, __LINE__);
	free(p1);
	void* p2 = malloc(500);
	if (p2 is null || p2 !is p1) __assert(__FILE__.ptr, "malloc after free must reuse the block".ptr, __LINE__);
	printf("malloc: free+malloc(500) reused the same block\n");

	// malloc: write, read back, 16-byte alignment
	ubyte* a = cast(ubyte*)malloc(100);
	if (a is null) __assert(__FILE__.ptr, "malloc(100) returned null".ptr, __LINE__);
	if (cast(ulong)a & 15) __assert(__FILE__.ptr, "malloc result not 16-byte aligned".ptr, __LINE__);
	for (size_t i = 0; i < 100; i++) a[i] = cast(ubyte)(i * 7 + 1);
	bool ok = true;
	for (size_t i = 0; i < 100; i++)
		if (a[i] != cast(ubyte)(i * 7 + 1)) { ok = false; break; }
	if (!ok) __assert(__FILE__.ptr, "malloc write/read mismatch".ptr, __LINE__);
	printf("malloc: 100 bytes written and read back, 16-byte aligned\n");

	// calloc: zeroed memory
	uint* c = cast(uint*)calloc(64, uint.sizeof);
	if (c is null) __assert(__FILE__.ptr, "calloc(64, 4) returned null".ptr, __LINE__);
	ok = true;
	for (size_t i = 0; i < 64; i++)
		if (c[i] != 0) { ok = false; break; }
	if (!ok) __assert(__FILE__.ptr, "calloc memory not zeroed".ptr, __LINE__);
	// calloc: n*size overflow -> null + ENOMEM
	errno = 0;
	void* ov = calloc(cast(size_t)-1, 2);
	if (ov !is null || errno != ENOMEM) __assert(__FILE__.ptr, "calloc overflow must fail with ENOMEM".ptr, __LINE__);
	printf("calloc: zeroed ok, n*size overflow -> null + ENOMEM\n");

	// malloc: size overflow -> null + ENOMEM
	errno = 0;
	if (malloc(cast(size_t)-1) !is null || errno != ENOMEM)
		__assert(__FILE__.ptr, "malloc(huge) must fail with ENOMEM".ptr, __LINE__);
	// near-SIZE_MAX request that passes the size guard must still fail
	// cleanly in extendHeap (page-rounding overflow) -> null + ENOMEM
	errno = 0;
	if (malloc(cast(size_t)-31) !is null || errno != ENOMEM)
		__assert(__FILE__.ptr, "malloc(SIZE_MAX-31) must fail with ENOMEM".ptr, __LINE__);

	// realloc grow: contents preserved
	ubyte* g = cast(ubyte*)malloc(32);
	if (g is null) __assert(__FILE__.ptr, "malloc(32) returned null".ptr, __LINE__);
	for (size_t i = 0; i < 32; i++) g[i] = cast(ubyte)(i + 3);
	ubyte* g2 = cast(ubyte*)realloc(g, 4096);
	if (g2 is null) __assert(__FILE__.ptr, "realloc(g, 4096) returned null".ptr, __LINE__);
	ok = true;
	for (size_t i = 0; i < 32; i++)
		if (g2[i] != cast(ubyte)(i + 3)) { ok = false; break; }
	if (!ok) __assert(__FILE__.ptr, "realloc grow lost contents".ptr, __LINE__);

	// realloc shrink: contents preserved
	ubyte* s = cast(ubyte*)realloc(g2, 16);
	if (s is null) __assert(__FILE__.ptr, "realloc(g2, 16) returned null".ptr, __LINE__);
	ok = true;
	for (size_t i = 0; i < 16; i++)
		if (s[i] != cast(ubyte)(i + 3)) { ok = false; break; }
	if (!ok) __assert(__FILE__.ptr, "realloc shrink lost contents".ptr, __LINE__);
	printf("realloc: grow to 4096 and shrink to 16 preserved contents\n");

	// realloc(NULL, n) == malloc(n); realloc(p, 0) frees and returns null
	void* r0 = realloc(null, 64);
	if (r0 is null) __assert(__FILE__.ptr, "realloc(null, 64) returned null".ptr, __LINE__);
	if (realloc(r0, 0) !is null) __assert(__FILE__.ptr, "realloc(p, 0) must return null".ptr, __LINE__);
	printf("realloc: null ptr -> malloc, size 0 -> free + null\n");

	// large allocation: forces brk extension beyond the initial heap
	ubyte* big = cast(ubyte*)malloc(1024 * 1024);
	if (big is null) __assert(__FILE__.ptr, "malloc(1MB) returned null".ptr, __LINE__);
	big[0] = 0xAA;
	big[1024 * 1024 - 1] = 0x55;
	if (big[0] != 0xAA || big[1024 * 1024 - 1] != 0x55)
		__assert(__FILE__.ptr, "1MB allocation write/read mismatch".ptr, __LINE__);
	free(big);
	printf("malloc: 1MB allocation (brk extension) ok\n");

	// malloc(0): minimal unique block (musl-style), freeable; free(null) is a no-op
	void* z = malloc(0);
	if (z is null) __assert(__FILE__.ptr, "malloc(0) must return a unique block".ptr, __LINE__);
	free(z);
	free(null);
	printf("malloc: malloc(0) returned a freeable block, free(null) ok\n");

	free(a);
	free(c);
	free(s);
	free(p2);
	printf("test_malloc: all checks passed\n");
}
