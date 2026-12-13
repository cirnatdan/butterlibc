module stdio.fflush;

import stdio;
import stdio.fopen : fopen_pool, fopen_used, MAX_FOPEN;

extern(C):
@nogc:
nothrow:

private int flush_one(FILE* stream)
{
	auto pwrite = cast(typeof(stream.write)*)&stream.write;
	if (*pwrite is null) return 0;
	auto pwpos = cast(ubyte**)&stream.wpos;
	auto pwbase = cast(ubyte**)&stream.wbase;
	auto pwend = cast(ubyte**)&stream.wend;
	auto pbuf = cast(ubyte**)&stream.buf;
	auto pbuf_size = cast(size_t*)&stream.buf_size;
	auto pflags = cast(uint*)&stream.flags;
	if (*pwpos > *pwbase)
	{
		// Pass 0-length data: __stdio_write already includes wbase..wpos
		// in its first iov, so this only triggers the flush of pending bytes.
		// Save/restore F_ERR since it is sticky and may have been set earlier.
		uint saved_err = *pflags & F_ERR;
		*pflags = *pflags & ~F_ERR;
		(*pwrite)(stream, null, 0);
		uint new_err = *pflags & F_ERR;
		*pflags = (*pflags & ~F_ERR) | saved_err | new_err;
		if (new_err) return -1;
		*pwpos = *pwbase;
		// restore write window (buf_size may be 0 for unbuffered streams)
		if (*pwend <= *pwbase)
			*pwend = *pbuf + BUFSIZ;
	}
	return 0;
}

int fflush(FILE* stream)
{
	if (stream is null)
	{
		// flush all live fopen pool output streams plus stdout/stderr
		int r = 0;
		for (int i = 0; i < MAX_FOPEN; i++)
			if (fopen_used[i])
				if (flush_one(&fopen_pool[i]) != 0) r = -1;
		if (stdout !is null && flush_one(stdout) != 0) r = -1;
		if (stderr !is null && flush_one(stderr) != 0) r = -1;
		return r;
	}
	return flush_one(stream);
}

// Called from crt0 before exit to flush all buffered output streams
extern(C) void __stdio_cleanup()
{
	fflush(null);
}
