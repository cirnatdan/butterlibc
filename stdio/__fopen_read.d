module stdio.__fopen_read;

import stdio;
import posix.sys.read : read;
import posix.sys.types : ssize_t;

extern(C):
@nogc:
nothrow:

// Direct read for fopen streams — avoids the cast(int) pointer truncation in __stdio_read
size_t __fopen_read(FILE *f, ubyte *buf, size_t len)
{
	ssize_t r = read(f.fd, buf, len);
	if (r <= 0)
	{
		auto pflags = cast(uint*)&f.flags;
		if (r == 0)
			*pflags = *pflags | F_EOF;
		else
			*pflags = *pflags | F_ERR;
		return 0;
	}
	return cast(size_t)r;
}
