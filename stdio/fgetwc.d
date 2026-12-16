module stdio.fgetwc;

import stdio;
import stdio.__fgetwc_unlocked;
import wchar_ : wint_t;

extern(C):
nothrow:
@nogc:

wint_t fgetwc(FILE* fp)
{
	wint_t c;
	c = __fgetwc_unlocked(fp);
	return c;
}
