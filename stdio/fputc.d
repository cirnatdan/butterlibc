module stdio.fputc;

import stdio;
import stdio.putc_unlocked : putc_unlocked;

extern(C):
nothrow:
@nogc:

int fputc(int c, FILE *f)
{
	return putc_unlocked(c, f);
}