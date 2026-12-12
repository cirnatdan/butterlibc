module stdio.__toread;

import stdio;

extern(C):
nothrow:
@nogc:

int __toread(FILE *f)
{
	int mode = f.mode | f.mode - 1;
	f.mode = mode;
	if (f.wpos != f.wbase) f.write(f, cast(const(ubyte*))0, cast(ulong)0);
	f.wpos = f.wbase = f.wend = cast(ubyte*)0;
	if (f.flags & F_NORD) {
		int flags = f.flags | F_ERR;
		f.flags = flags;
		return EOF;
	}
	f.rpos = f.rend = f.buf + f.buf_size;
	return (f.flags & F_EOF) ? EOF : 0;
}
