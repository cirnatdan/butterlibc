module stdio.feof;

import stdio;

extern(C):
@nogc:
nothrow:

pure int feof(FILE* stream)
{
	if (stream is null) return 0;
	return (stream.flags & F_EOF) ? 1 : 0;
}
