module stdio.fflush;

import stdio;

extern(C):
@nogc:
nothrow:

int fflush(FILE* stream)
{
	if (stream is null) return 0;
	auto pwrite = cast(typeof(stream.write)*)&stream.write;
	if (*pwrite is null) return 0;
	auto pwpos = cast(ubyte**)&stream.wpos;
	auto pwbase = cast(ubyte**)&stream.wbase;
	if (*pwpos > *pwbase)
	{
		size_t len = cast(size_t)(*pwpos - *pwbase);
		if ((*pwrite)(stream, *pwbase, len) != len)
			return -1;
		*pwpos = *pwbase;
	}
	return 0;
}
