module stdio.getc_unlocked;

import stdio;
import stdio.__uflow;

extern(C):
nothrow:
@nogc:

int getc_unlocked(FILE *f)
{
	if (f.rpos != f.rend) {
		int c = *f.rpos;
		auto rnext = f.rpos + 1;
		f.rpos = rnext;
		return c;
	}
	return __uflow(f);
}
