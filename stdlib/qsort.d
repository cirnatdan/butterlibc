module stdlib.qsort;

// qsort(): in-place heapsort. O(n log n) worst case, no recursion, so no
// stack-depth concerns and no O(n^2) worst case like plain quicksort.
// Elements are swapped through a single scratch element: a fixed 256-byte
// stack buffer for small elements, or one malloc'd block of `size` bytes for
// larger ones (freed before returning). If that allocation fails, swap falls
// back to a byte-wise exchange so the sort still completes.

// Signatures live in the package modules; import them instead of redefining
// them here: malloc/free and the C comparator type from stdlib (package.d),
// memcpy from string (string.d).
import stdlib : _compare_fp_t, malloc, free;
import string : memcpy;

extern (C):
@nogc:
nothrow:

///
void qsort(void* base, size_t nmemb, size_t size, _compare_fp_t compar)
{
	if (base is null || compar is null || size == 0 || nmemb < 2)
		return;

	ubyte[STACK_TMP] stackTmp = void;
	void* tmp = size <= STACK_TMP ? stackTmp.ptr : malloc(size);
	// tmp stays null if malloc failed (errno == ENOMEM): swap() then uses a
	// byte-wise exchange, so the sort still completes.

	// _compare_fp_t is @system (matching the C prototype), so call it through
	// a nothrow/@nogc view of the same pointer.
	CmpFnNT cmp = cast(CmpFnNT)compar;

	ubyte* arr = cast(ubyte*)base;
	// build a max-heap over the whole array
	for (size_t i = nmemb / 2; i-- > 0;)
		siftDown(arr, nmemb, i, size, tmp, cmp);
	// repeatedly move the heap max to the end of the shrinking heap
	for (size_t end = nmemb - 1; end > 0; end--)
	{
		swap(arr, arr + end * size, size, tmp);
		siftDown(arr, end, 0, size, tmp, cmp);
	}

	if (size > STACK_TMP && tmp !is null)
		free(tmp);
}

private extern (D):

enum STACK_TMP = 256; // max element size swapped via the stack buffer

// private nothrow/@nogc view of _compare_fp_t (same signature, callable from
// nothrow code); the cast at the call site is a no-op at runtime
alias CmpFnNT = extern(C) @nogc nothrow int function(const void*, const void*);

// Swap two `size`-byte elements. Uses the scratch buffer `tmp` when there is
// one; a null tmp (malloc failed) falls back to a byte-wise exchange.
void swap(ubyte* a, ubyte* b, size_t size, void* tmp) @nogc nothrow
{
	if (tmp !is null)
	{
		memcpy(tmp, a, size);
		memcpy(a, b, size);
		memcpy(b, tmp, size);
	}
	else
	{
		for (size_t i = 0; i < size; i++)
		{
			ubyte t = a[i];
			a[i] = b[i];
			b[i] = t;
		}
	}
}

// Restore the max-heap property for the subtree rooted at index `root`,
// within the heap of `n` elements at `arr`.
void siftDown(ubyte* arr, size_t n, size_t root, size_t size, void* tmp, CmpFnNT cmp) @nogc nothrow
{
	size_t i = root;
	for (;;)
	{
		size_t child = 2 * i + 1; // left child
		if (child >= n)
			break;
		if (child + 1 < n && cmp(arr + (child + 1) * size, arr + child * size) > 0)
			child++; // right child outranks the left one
		if (cmp(arr + child * size, arr + i * size) <= 0)
			break;
		swap(arr + i * size, arr + child * size, size, tmp);
		i = child;
	}
}
