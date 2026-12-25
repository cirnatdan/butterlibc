module string.strcat;

extern(C):
@nogc:
nothrow:

///
char* strcat(return char* s1, scope const char* s2) pure
{
	char* ret = s1;
	const(char)* p = s2;
	while (*s1) s1++;
	while ((*s1++ = *p++) != '\0') {}
	return ret;
}
