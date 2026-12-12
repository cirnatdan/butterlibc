module stdio.fread;

import stdio;

extern(C):
@nogc:
nothrow:

size_t fread(scope void* ptr, size_t size, size_t nmemb, FILE* stream)
{
	if (stream is null || ptr is null || size == 0) return 0;
	size_t total = size * nmemb;
	ubyte* dest = cast(ubyte*)ptr;
	size_t got = 0;

	auto prpos = cast(ubyte**)&stream.rpos;
	auto prend = cast(ubyte**)&stream.rend;
	auto pread = cast(typeof(stream.read)*)&stream.read;

	while (got < total)
	{
		// drain buffer first if present
		if (*prpos < *prend)
		{
			size_t avail = cast(size_t)(*prend - *prpos);
			size_t want = total - got;
			size_t n = avail < want ? avail : want;
			for (size_t i = 0; i < n; i++)
				dest[got + i] = (*prpos)[i];
			*prpos += n;
			got += n;
			continue;
		}
		// direct read into remaining space
		if (*pread is null) break;
		size_t want = total - got;
		size_t n = (*pread)(stream, dest + got, want);
		if (n == 0) break;
		got += n;
	}
	return got / size;
}
