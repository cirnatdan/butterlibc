module string.strrchr;

extern(C):
@nogc:
nothrow:

// musl __strrchr: last occurrence of c in s; c==0 matches the terminating
// NUL, so the scan always includes it. Signature matches the declaration
// in string/package.d so direct importers get the same const-correct
// interface.
inout(char)* strrchr(return inout(char)* s, int c) pure
{
	inout(char)* r = null;
	ubyte uc = cast(ubyte)c;
	for (;;)
	{
		if (*cast(ubyte*)s == uc) r = s;
		if (*s == '\0') break;
		s++;
	}
	return r;
}
