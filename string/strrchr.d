module string.strrchr;

extern(C):
@nogc:
nothrow:

// musl __strrchr: last occurrence of c in s; c==0 matches the terminating
// NUL, so the scan always includes it.
char* strrchr(char* s, int c) pure
{
	char* r = null;
	ubyte uc = cast(ubyte)c;
	for (;;)
	{
		if (*cast(ubyte*)s == uc) r = s;
		if (*s == '\0') break;
		s++;
	}
	return r;
}
