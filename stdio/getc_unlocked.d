module stdio.getc_unlocked;

import stdio;
import stdio.__uflow;

extern(C):
nothrow:
@nogc:

int getc_unlocked(FILE *f)
{
	if (f.rpos != f.rend) {
		*(f).rpos = cast(ubyte)(*(f).rpos + 1);
		return *(f).rpos;
	}
	return __uflow(f);
}
