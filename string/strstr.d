module string.strstr;

extern(C):
@nogc:
nothrow:

// musl strstr (simple variant): first occurrence of the needle s2 in the
// haystack s1; an empty needle matches at s1. Signature matches the
// declaration in string/package.d so direct importers get the same
// const-correct interface.
inout(char)* strstr(return inout(char)* s1, scope const char* s2) pure
{
	if (*s2 == '\0') return s1;
	for (; *s1 != '\0'; s1++)
	{
		if (*s1 != *s2) continue;
		const(char)* h = s1 + 1;
		const(char)* n = s2 + 1;
		for (;;)
		{
			if (*n == '\0') return s1;
			if (*h != *n) break;
			h++;
			n++;
		}
	}
	return null;
}
