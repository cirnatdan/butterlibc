module string.strncmp;

extern(C):
@nogc:
nothrow:

///
int strncmp(scope const char* s1, scope const char* s2, size_t n) pure
{
	for (size_t i = 0; i < n; i++)
	{
		if (s1[i] != s2[i])
			return cast(ubyte)s1[i] - cast(ubyte)s2[i];
		if (s1[i] == '\0')
			return 0;
	}
	return 0;
}
