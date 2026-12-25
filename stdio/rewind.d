module stdio.rewind;

import stdio;

extern(C):
@nogc:
nothrow:

// NetBSD rewind: fseek(0, SEEK_SET) + clearerr. fseek already cleared
// F_EOF on success; clear both status flags here unconditionally.
void rewind(FILE* stream)
{
	if (stream is null) return;
	fseek(stream, 0, SEEK_SET);
	auto pflags = cast(uint*)&stream.flags;
	*pflags = *pflags & ~(F_EOF | F_ERR);
}
