module stdio.putc;

import stdio;

extern(C):
@nogc:
nothrow:

int putc(int c, FILE* stream)
{
	if (stream is null) return -1;
	auto pflags = cast(uint*)&stream.flags;
	if (*pflags & F_NOWR)
	{
		*pflags = *pflags | F_ERR;
		return -1;
	}
	auto pwrite = cast(typeof(stream.write)*)&stream.write;
	if (*pwrite is null) return -1;

	auto pwpos = cast(ubyte**)&stream.wpos;
	auto pwend = cast(ubyte**)&stream.wend;
	auto plbf = cast(int*)&stream.lbf;

	if (*pwend is null || *pwpos is null)
	{
		ubyte b = cast(ubyte)c;
		if ((*pwrite)(stream, &b, 1) != 1) return -1;
		return b;
	}

	// line-buffered: flush when char matches lbf delimiter
	if (*plbf >= 0 && c == *plbf && *pwpos < *pwend)
	{
		*(*pwpos) = cast(ubyte)c;
		*pwpos += 1;
		if (fflush(stream) != 0) return -1;
		return cast(ubyte)c;
	}

	if (*pwpos < *pwend)
	{
		*(*pwpos) = cast(ubyte)c;
		*pwpos += 1;
		return cast(ubyte)c;
	}
	if (fflush(stream) != 0) return -1;
	*(*pwpos) = cast(ubyte)c;
	*pwpos += 1;
	return cast(ubyte)c;
}
