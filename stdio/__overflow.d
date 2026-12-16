module stdio.__overflow;

import stdio;
import stdio.__towrite;

extern(C):
nothrow:
@nogc:

int __overflow(FILE *f, int _c)
{
	ubyte c = cast(ubyte)_c;

	if (!f.wend && __towrite(f)) return EOF;
	if (f.wpos != f.wend && c != f.lbf) {
		*f.wpos = c;
		auto wnext = f.wpos + 1;
		f.wpos = wnext;
		return c;
	}
	if (f.write(f, &c, 1) != 1) return EOF;
	return c;
}
