module stdio.ferror;

import stdio;

extern(C):
@nogc:
nothrow:

pure int ferror(FILE* stream)
{
	if (stream is null) return 0;
	return (stream.flags & F_ERR) ? 1 : 0;
}
