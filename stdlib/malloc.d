// Simple brk(2)-based heap allocator (v1: brk only, no mmap threshold).
//
// The heap is one contiguous region [heapStart, heapEnd) grown on demand via
// brk(2). It is carved into blocks, each with a 16-byte header:
//
//     [ Header | payload ... ]
//
// The free list is a singly-linked, address-ordered list of free blocks
// linked through Header.next; free() pushes the block onto it and coalesces
// physically adjacent free blocks. malloc() is first-fit with splitting.
//
// Not thread-safe: no locks/atomics, single-threaded initial-thread model
// (like the rest of butterlibc's syscall layer).

version (Linux_Musl):

extern (C):
@nogc:
nothrow:

import sys.linux.syscalls : syscall, SYS;
import errno : errno, ENOMEM;

// provided by string/memcpy.d and string.d (linked from string/memcpy.o / string.o)
extern (C) @nogc nothrow void* memcpy(void* dest, const void* src, size_t n);
extern (C) @nogc nothrow void* memset(void* s, int c, size_t n);

///
void* malloc(size_t size)
{
	// malloc(0) returns a minimal unique block (musl-style), not null.
	if (size == 0)
		size = 1;
	if (size > size_t.max - HEADER_SIZE - (ALIGNMENT - 1))
	{
		errno = ENOMEM;
		return null;
	}
	size_t need = HEADER_SIZE + roundUp(size);
	for (;;)
	{
		// first fit in the free list
		Header** pp = &freeList;
		for (Header* h = freeList; h !is null; pp = &h.next, h = h.next)
		{
			if (blkSize(h) < need)
				continue;
			*pp = h.next; // unlink
			size_t rest = blkSize(h) - need;
			if (rest >= HEADER_SIZE + ALIGNMENT)
			{
				// split: tail becomes a new free block
				Header* r = cast(Header*)(cast(ulong)h + need);
				r.size = rest | 1;
				h.size = need;
				insertFree(r);
			}
			else
			{
				h.size = blkSize(h); // keep whole block, clear free flag
			}
			return cast(void*)(cast(ulong)h + HEADER_SIZE);
		}
		// nothing fits: extend the heap and retry (the new block always fits)
		if (extendHeap(need) is null)
			return null; // errno set
	}
}

///
void* calloc(size_t nmemb, size_t size)
{
	if (size != 0 && nmemb > size_t.max / size)
	{
		errno = ENOMEM;
		return null;
	}
	size_t total = nmemb * size;
	void* p = malloc(total);
	if (p !is null && total != 0)
		memset(p, 0, total);
	return p;
}

///
void* realloc(void* ptr, size_t size)
{
	if (ptr is null)
		return malloc(size);
	if (size == 0)
	{
		free(ptr);
		return null;
	}
	if (size > size_t.max - HEADER_SIZE - (ALIGNMENT - 1))
	{
		errno = ENOMEM;
		return null;
	}
	Header* h = cast(Header*)ptr - 1;
	size_t oldPayload = blkSize(h) - HEADER_SIZE;
	size_t need = HEADER_SIZE + roundUp(size);
	if (need <= blkSize(h))
	{
		// shrink (or same size): split off the tail if it is worth a block
		size_t rest = blkSize(h) - need;
		if (rest >= HEADER_SIZE + ALIGNMENT)
		{
			Header* r = cast(Header*)(cast(ulong)h + need);
			r.size = rest | 1;
			h.size = need;
			insertFree(r);
		}
		return ptr;
	}
	// grow in place if the physically next block is free and big enough
	Header* nxt = cast(Header*)(cast(ulong)h + blkSize(h));
	if (cast(ulong)nxt < cast(ulong)heapEnd && blkFree(nxt)
	    && blkSize(h) + blkSize(nxt) >= need)
	{
		Header** pp = &freeList;
		while (*pp !is null && *pp != nxt)
			pp = &(*pp).next;
		if (*pp == nxt)
			*pp = nxt.next; // unlink nxt
		h.size = blkSize(h) + blkSize(nxt); // stays allocated
		size_t rest = blkSize(h) - need;
		if (rest >= HEADER_SIZE + ALIGNMENT)
		{
			Header* r = cast(Header*)(cast(ulong)h + need);
			r.size = rest | 1;
			h.size = need;
			insertFree(r);
		}
		return ptr;
	}
	// otherwise: allocate, copy, free
	void* np = malloc(size);
	if (np is null)
		return null;
	memcpy(np, ptr, oldPayload < size ? oldPayload : size);
	free(ptr);
	return np;
}

///
void free(void* ptr)
{
	// null-safe; no validation that ptr came from malloc (like most minimal libcs)
	if (ptr is null)
		return;
	Header* h = cast(Header*)ptr - 1;
	h.size = blkSize(h) | 1; // mark free, keep size
	insertFree(h);
}

private extern (D):

enum size_t ALIGNMENT = 16;        // payload alignment in bytes
enum size_t PAGE = 4096;            // brk extension granularity
enum size_t MIN_EXTEND = 64 * 1024; // minimum brk extension

struct Header
{
	size_t size;  // total block size incl. header, multiple of 16; bit 0 = free flag
	Header* next; // free-list link (valid only while the block is free)
}

enum size_t HEADER_SIZE = (Header.sizeof + ALIGNMENT - 1) & ~(ALIGNMENT - 1);

__gshared Header* freeList; // address-ordered list of free blocks
__gshared void* heapStart;   // first byte of the heap (16-aligned)
__gshared void* heapEnd;     // current brk, one past the last heap byte

size_t blkSize(Header* h) @nogc nothrow
{
	return h.size & ~cast(size_t)(ALIGNMENT - 1);
}

bool blkFree(Header* h) @nogc nothrow
{
	return (h.size & 1) != 0;
}

size_t roundUp(size_t n) @nogc nothrow
{
	return (n + (ALIGNMENT - 1)) & ~(ALIGNMENT - 1);
}

// Insert a free block into the address-ordered free list, coalescing with
// physically adjacent free neighbours.
void insertFree(Header* h) @nogc nothrow
{
	Header** pp = &freeList;
	Header* prev = null;
	while (*pp !is null && cast(ulong)*pp < cast(ulong)h)
	{
		prev = *pp;
		pp = &(*pp).next;
	}
	if (prev !is null && cast(ulong)prev + blkSize(prev) == cast(ulong)h)
	{
		prev.size += blkSize(h); // merge h into prev (both free)
		h = prev;
	}
	else
	{
		h.next = *pp;
		*pp = h;
	}
	Header* nxt = h.next;
	if (nxt !is null && cast(ulong)h + blkSize(h) == cast(ulong)nxt)
	{
		h.size += blkSize(nxt); // merge nxt into h
		h.next = nxt.next;
	}
}

// Grow the heap with brk(2) so a block of at least `need` bytes fits.
// Returns the new free block, or null with errno set.
Header* extendHeap(size_t need) @nogc nothrow
{
	if (heapStart is null)
	{
		long r = syscall(SYS.brk, cast(long)0); // brk(0): query current break
		if (r < 0)
		{
			errno = cast(int)(-r);
			return null;
		}
		ulong b = (cast(ulong)r + (ALIGNMENT - 1)) & ~(cast(ulong)ALIGNMENT - 1);
		if (b != cast(ulong)r) // extend the initial break up to 16-byte alignment
		{
			long r2 = syscall(SYS.brk, cast(long)b);
			if (r2 < 0 || cast(ulong)r2 != b)
			{
				errno = ENOMEM;
				return null;
			}
		}
		heapStart = cast(void*)b;
		heapEnd = cast(void*)b;
	}
	if (need > size_t.max - (PAGE - 1)) // page rounding must not wrap
	{
		errno = ENOMEM;
		return null;
	}
	size_t amount = need > MIN_EXTEND ? need : MIN_EXTEND;
	amount = (amount + (PAGE - 1)) & ~(PAGE - 1);
	if (amount > size_t.max - cast(ulong)heapEnd) // heapEnd + amount must not wrap
	{
		errno = ENOMEM;
		return null;
	}
	void* newEnd = cast(void*)(cast(ulong)heapEnd + amount);
	long r = syscall(SYS.brk, cast(long)newEnd);
	// brk returns the (unchanged) old break on failure, -errno on error
	if (r < 0 || cast(ulong)r != cast(ulong)newEnd)
	{
		if (r < 0 && r >= -4095)
			errno = cast(int)(-r);
		else
			errno = ENOMEM;
		return null;
	}
	Header* h = cast(Header*)heapEnd;
	h.size = amount | 1;
	heapEnd = newEnd;
	insertFree(h);
	return h;
}
