module stdlib.perror;

import stdio : stderr;
import stdio.fprintf : fprintf;
import string : strerror;
import errno : errno;

extern(C):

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
