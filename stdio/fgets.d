module stdio.fgets;

import stdio;

extern(C):
@nogc:
nothrow:

char* fgets(char* s, int n, FILE* stream)
{
	if (s is null || stream is null || n <= 0) return null;

	int i = 0;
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
			if (*pread is null)
			{
				*pflags = *pflags | F_ERR;
				return null;
			}
			ubyte b;
			if ((*pread)(stream, &b, 1) != 1)
				break;
			c = b;
		}
		s[i++] = cast(char)c;
		if (c == '\n') break;
	}
	// error takes precedence over partial data
	if (*pflags & F_ERR) return null;
	if (i == 0) return null;
	s[i] = 0;
	return s;
}
