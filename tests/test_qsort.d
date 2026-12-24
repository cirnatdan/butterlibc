import stdio.printf;
import stdlib.qsort : qsort;
import prng.rand : rand, srand;

// `assert` is a D keyword, so module exit.assert cannot be imported;
// declared here like in the other test files
@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

extern(C) @nogc nothrow int cmp_int(const void* a, const void* b)
{
	int x = *cast(const int*)a;
	int y = *cast(const int*)b;
	return x < y ? -1 : (x > y ? 1 : 0);
}

// strcmp() in string.d is still a stub returning 0, so compare byte-wise here
// (same semantics as strcmp) over an array of char* elements.
extern(C) @nogc nothrow int cmp_str(const void* a, const void* b)
{
	const(char)* s1 = *cast(const(char)**)a;
	const(char)* s2 = *cast(const(char)**)b;
	while (*s1 != '\0' && *s1 == *s2)
	{
		s1++;
		s2++;
	}
	return cast(int)(cast(ubyte)*s1 - cast(ubyte)*s2);
}

// 304 bytes: larger than qsort's 256-byte stack scratch, so sorting this
// exercises the malloc'd temp-element path.
private struct Big { int key; ubyte[300] payload; }

@nogc
extern (C) void test_qsort() {
	// int array, unsorted
	int[6] arr = [5, 3, 8, 1, 9, 2];
	qsort(arr.ptr, arr.length, int.sizeof, &cmp_int);
	int[6] expected = [1, 2, 3, 5, 8, 9];
	foreach (i; 0 .. arr.length)
		if (arr[i] != expected[i])
			__assert(__FILE__.ptr, "qsort: int array must come out ascending".ptr, __LINE__);
	printf("qsort: {5,3,8,1,9,2} -> {1,2,3,5,8,9}\n");

	// strings (char* elements) with a strcmp-style comparator
	const(char)*[4] words = ["pear".ptr, "apple".ptr, "orange".ptr, "banana".ptr];
	qsort(words.ptr, words.length, words[0].sizeof, &cmp_str);
	const(char)*[4] wordsExpected = ["apple".ptr, "banana".ptr, "orange".ptr, "pear".ptr];
	foreach (i; 0 .. words.length)
		if (cmp_str(&words[i], &wordsExpected[i]) != 0)
			__assert(__FILE__.ptr, "qsort: string array must come out ascending".ptr, __LINE__);
	printf("qsort: strings -> apple banana orange pear\n");

	// already-sorted input stays sorted
	int[5] sortedArr = [1, 2, 3, 4, 5];
	qsort(sortedArr.ptr, sortedArr.length, int.sizeof, &cmp_int);
	foreach (i; 1 .. sortedArr.length)
		if (sortedArr[i] < sortedArr[i - 1])
			__assert(__FILE__.ptr, "qsort: already-sorted input changed".ptr, __LINE__);
	printf("qsort: already-sorted array unchanged\n");

	// reverse-sorted input comes out sorted
	int[5] rev = [5, 4, 3, 2, 1];
	qsort(rev.ptr, rev.length, int.sizeof, &cmp_int);
	foreach (i; 1 .. rev.length)
		if (rev[i] < rev[i - 1])
			__assert(__FILE__.ptr, "qsort: reverse-sorted input not ascending".ptr, __LINE__);
	printf("qsort: reverse-sorted array -> ascending\n");

	// nmemb 0 and 1 are no-ops
	int[1] one = [42];
	qsort(one.ptr, 1, int.sizeof, &cmp_int);
	if (one[0] != 42) __assert(__FILE__.ptr, "qsort: nmemb=1 must not change the element".ptr, __LINE__);
	qsort(null, 0, int.sizeof, &cmp_int);
	printf("qsort: nmemb 0/1 are no-ops\n");

	// larger array (64 elements, descending) to exercise all heap levels
	int[64] big;
	foreach (i; 0 .. big.length) big[i] = cast(int)(big.length - i);
	qsort(big.ptr, big.length, int.sizeof, &cmp_int);
	foreach (i; 1 .. big.length)
		if (big[i] < big[i - 1])
			__assert(__FILE__.ptr, "qsort: 64-element descending input not ascending".ptr, __LINE__);
	printf("qsort: 64-element descending array -> ascending\n");

	// elements larger than the 256-byte stack scratch use the malloc'd buffer
	// (cmp_int reads the leading int key of Big)
	Big[4] bigs = [Big(3), Big(1), Big(4), Big(2)];
	qsort(bigs.ptr, bigs.length, Big.sizeof, &cmp_int);
	foreach (i; 0 .. bigs.length)
		if (bigs[i].key != cast(int)(i + 1))
			__assert(__FILE__.ptr, "qsort: large-element array must come out ascending".ptr, __LINE__);
	printf("qsort: %d-byte elements (malloc scratch) -> ascending\n", cast(int)Big.sizeof);

	// duplicate keys sort correctly
	int[6] dup = [3, 1, 3, 1, 2, 2];
	qsort(dup.ptr, dup.length, int.sizeof, &cmp_int);
	int[6] dupExpected = [1, 1, 2, 2, 3, 3];
	foreach (i; 0 .. dup.length)
		if (dup[i] != dupExpected[i])
			__assert(__FILE__.ptr, "qsort: duplicates must come out ascending".ptr, __LINE__);
	printf("qsort: duplicates {3,1,3,1,2,2} -> {1,1,2,2,3,3}\n");

	// randomized stress: 1000 elements from rand(); must come out ascending
	// and remain a permutation of the input (checked via the element sum)
	enum N = 1000;
	int[N] rnd;
	srand(12345);
	long sumBefore = 0;
	foreach (i; 0 .. N)
	{
		rnd[i] = rand();
		sumBefore += rnd[i];
	}
	qsort(rnd.ptr, N, int.sizeof, &cmp_int);
	long sumAfter = 0;
	foreach (i; 0 .. N)
	{
		if (i > 0 && rnd[i] < rnd[i - 1])
			__assert(__FILE__.ptr, "qsort: randomized array not ascending".ptr, __LINE__);
		sumAfter += rnd[i];
	}
	if (sumAfter != sumBefore)
		__assert(__FILE__.ptr, "qsort: randomized array is not a permutation (sum changed)".ptr, __LINE__);
	printf("qsort: 1000 randomized elements -> ascending permutation\n");

	printf("test_qsort: all checks passed\n");
}
