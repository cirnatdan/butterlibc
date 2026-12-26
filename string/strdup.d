module string.strdup;

import stdlib : malloc;
import string : strlen, memcpy;

extern(C):
@nogc:
nothrow:

///
char* strdup(scope const char* s)
{
	if (s is null) return null;
	size_t len = strlen(s) + 1;
	char* p = cast(char*)malloc(len);
	if (p is null) return null;
	memcpy(p, s, len);
	return p;
}
