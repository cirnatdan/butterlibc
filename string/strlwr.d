module string.strlwr;

import ctype : tolower;

extern(C):
@nogc:
nothrow:

///
char* strlwr(return char* s)
{
	char* p = s;
	while (*p)
	{
		*p = cast(char)tolower(cast(ubyte)*p);
		p++;
	}
	return s;
}
