module stdio.fclose;

import stdio;
import stdio.fopen : fopen_pool, fopen_used, MAX_FOPEN;

extern(C):
@nogc:
nothrow:

int fclose(FILE* stream)
{
	if (stream is null) return -1;
	int r = fflush(stream);
	auto pclose = cast(int function(FILE*) @nogc nothrow*)&stream.close;
	if (*pclose !is null)
		(*pclose)(stream);
	// free the slot if it belongs to the fopen pool
	FILE* pool_end = fopen_pool.ptr + MAX_FOPEN;
	if (stream >= fopen_pool.ptr && stream < pool_end)
	{
		int slot = cast(int)(stream - fopen_pool.ptr);
		fopen_used[slot] = false;
	}
	auto pflags = cast(uint*)&stream.flags;
	*pflags = 0;
	return r;
}
