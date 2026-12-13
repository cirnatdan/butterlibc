module stdio.putc_unlocked;

import stdio;
import stdio.__overflow;

extern(C):
nothrow:
@nogc:

package int putc_unlocked(int c, FILE *f)
{
	if ((cast(ubyte)c != f.lbf) && (f.wpos != f.wend)) {
		auto next = f.wpos + 1;
		f.wpos = next;
		return *f.wpos = cast(ubyte)c;
	} else {
		return __overflow(f, cast(ubyte)c);
	}
}
