module stdio.__uflow;

import stdio;
import stdio.__toread;

extern(C):
nothrow:
@nogc:

int __uflow(FILE *f)
{
	ubyte c;
	if (!__toread(f) && f.read(f, &c, 1)==1) return c;
	return EOF;
}
