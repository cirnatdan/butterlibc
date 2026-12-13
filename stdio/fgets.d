module stdio.fgets;

import stdio;

extern(C):
@nogc:
nothrow:

char* fgets(char* s, int n, FILE* stream)
{
	if (s is null || stream is null || n <= 0) return null;

	// byte-input establishes byte orientation (C99)
	auto pmode = cast(int*)&stream.mode;
	if (*pmode == 0) *pmode = -1;

	if (n == 1) { s[0] = 0; return s; }

	int i = 0;
	bool read_error = false;
	auto prpos = cast(ubyte**)&stream.rpos;
	auto prend = cast(ubyte**)&stream.rend;
	auto pread = cast(typeof(stream.read)*)&stream.read;
	auto pflags = cast(uint*)&stream.flags;

	while (i < n - 1)
	{
		int c;
		if (*prpos < *prend)
		{
			c = *(*prpos);
			*prpos += 1;
		}
		else
		{
			if (*pflags & F_EOF) break;
			if (*pread is null)
			{
				*pflags = *pflags | F_ERR;
				return null;
			}
			ubyte b;
			if ((*pread)(stream, &b, 1) != 1)
			{
				// read returned 0: error if F_EOF is not set
				if (!(*pflags & F_EOF)) read_error = true;
				break;
			}
			c = b;
		}
		s[i++] = cast(char)c;
		if (c == '\n') break;
	}
	if (read_error) return null;
	if (i == 0) return null;
	s[i] = 0;
	return s;
}
