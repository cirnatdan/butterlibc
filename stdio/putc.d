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

	// byte-output establishes byte orientation (C99)
	auto pmode = cast(int*)&stream.mode;
	if (*pmode == 0) *pmode = -1;

	auto pwpos = cast(ubyte**)&stream.wpos;
	auto pwend = cast(ubyte**)&stream.wend;
	auto plbf = cast(int*)&stream.lbf;
	auto pbuf_size = cast(size_t*)&stream.buf_size;
	ubyte uc = cast(ubyte)c;

	// unbuffered stream (wend null, or zero-capacity buffer): direct write
	if (*pwend is null || *pwpos is null || *pbuf_size == 0)
	{
		if ((*pwrite)(stream, &uc, 1) != 1) return -1;
		return uc;
	}

	// line-buffered: flush when char matches lbf delimiter
	if (*plbf >= 0 && uc == cast(ubyte)*plbf)
	{
		if (*pwpos < *pwend)
		{
			*(*pwpos) = uc;
			*pwpos += 1;
		}
		else
		{
			if (fflush(stream) != 0) return -1;
			*(*pwpos) = uc;
			*pwpos += 1;
		}
		if (fflush(stream) != 0) return -1;
		return uc;
	}

	if (*pwpos < *pwend)
	{
		*(*pwpos) = uc;
		*pwpos += 1;
		return uc;
	}
	if (fflush(stream) != 0) return -1;
	*(*pwpos) = uc;
	*pwpos += 1;
	return uc;
}
