module string.strncat;

extern(C):
@nogc:
nothrow:

///
char* strncat(return char* s1, scope const char* s2, size_t n) pure
{
	char* ret = s1;
	while (*s1) s1++;
	size_t i = 0;
	while (i < n && s2[i] != '\0')
	{
		*s1++ = s2[i];
		i++;
	}
	*s1 = '\0';
	return ret;
}
