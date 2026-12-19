module stdio.putc_unlocked;

import stdio;
import stdio.__overflow;

extern(C):
nothrow:
@nogc:

package int putc_unlocked(int c, FILE *f)
{
	// byte-output establishes byte orientation (C99)
	if (f.mode == 0) f.mode = -1;
	if ((cast(ubyte)c != f.lbf) && (f.wpos != f.wend)) {
		*f.wpos = cast(ubyte)c;
		auto wnext = f.wpos + 1;
		f.wpos = wnext;
		return cast(ubyte)c;
	} else {
		return __overflow(f, cast(ubyte)c);
	}
}
