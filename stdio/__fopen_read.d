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
	auto pflags = cast(uint*)&f.flags;
	if (*pflags & F_EOF) return 0;
	ssize_t r = read(f.fd, buf, len);
	if (r <= 0)
	{
		*pflags = *pflags | (r == 0 ? F_EOF : F_ERR);
		return 0;
	}
	return cast(size_t)r;
}
