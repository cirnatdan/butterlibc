module stdlib.perror;

import stdio : FILE, stderr;
import errno : errno;

// lives in string/strerror.d; declared here because root module `string`
// (string.d) conflicts with the `string` package on cross-module imports
extern(C) @nogc nothrow char* strerror(int errnum);

// lives in stdio/fprintf.d, which is not declared @nogc nothrow; declared
// here so perror can stay @nogc nothrow (vfprintf only uses a stack buffer
// and never allocates or throws in this implementation)
extern(C) @nogc nothrow int fprintf(FILE* stream, const char* format, ...);

extern(C):
@nogc:
nothrow:

// perror(): print "<s>: <strerror(errno)>\n" to stderr; a null or empty s
// prints just the error message. errno is saved and restored so the call
// does not modify it (matches musl perror.c).
void perror(const char* s)
{
	const int e = errno;
	if (s !is null && *s != '\0')
		fprintf(stderr, "%s: %s\n", s, strerror(e));
	else
		fprintf(stderr, "%s\n", strerror(e));
	errno = e;
}
