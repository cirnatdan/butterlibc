module string.strcasecmp;

import ctype : tolower;

extern(C):
@nogc:
nothrow:

///
int strcasecmp(scope const char* s1, scope const char* s2)
{
	const(ubyte)* p1 = cast(const(ubyte)*)s1;
	const(ubyte)* p2 = cast(const(ubyte)*)s2;
	while (*p1 != 0 && tolower(*p1) == tolower(*p2))
	{
		p1++;
		p2++;
	}
	return tolower(*p1) - tolower(*p2);
}

///
int strncasecmp(scope const char* s1, scope const char* s2, size_t n)
{
	for (size_t i = 0; i < n; i++)
	{
		int c1 = tolower(cast(ubyte)s1[i]);
		int c2 = tolower(cast(ubyte)s2[i]);
		if (c1 != c2)
			return c1 - c2;
		if (s1[i] == '\0')
			return 0;
	}
	return 0;
}
