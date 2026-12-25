module stdio.ftell;

import stdio;
import config : c_long;
import errno : errno, EBADF, EOVERFLOW, ESPIPE;
import posix.sys.types : off_t;

extern(C):
@nogc:
nothrow:

// musl __ftello_unlocked: raw fd position adjusted for buffered data.
// Unlike musl, where read and write modes are exclusive, both buffers can
// be non-null here (fopen with '+' sets up the read and write windows
// together), so each adjustment is applied independently.
c_long ftell(FILE* stream)
{
	if (stream is null)
	{
		errno = EBADF;
		return -1;
	}

	auto prpos = cast(ubyte**)&stream.rpos;
	auto prend = cast(ubyte**)&stream.rend;
	auto pwpos = cast(ubyte**)&stream.wpos;
	auto pwbase = cast(ubyte**)&stream.wbase;
	auto pflags = cast(uint*)&stream.flags;
	// the seek field is declared without @nogc/nothrow in the FILE struct;
	// cast it like fclose.d does for the close field
	auto pseek = cast(off_t function(FILE*, off_t, int) @nogc nothrow*)&stream.seek;

	if (*pseek is null)
	{
		errno = ESPIPE;
		return -1;
	}

	// musl: on append-mode streams with pending output, base the position
	// on SEEK_END — O_APPEND places the pending bytes at end of file,
	// not at the current offset
	int whence = (*pflags & F_APP) && *pwpos != *pwbase ? SEEK_END : SEEK_CUR;
	off_t pos = (*pseek)(stream, 0, whence);
	if (pos < 0)
	{
		// raw lseek result: negative is -errno (ESPIPE for pipes)
		errno = cast(int)(-pos);
		return -1;
	}

	// unread read-ahead data: the fd is ahead of the logical position
	if (*prend !is null)
		pos += *prpos - *prend;
	// pending write data: the fd is behind the logical position
	if (*pwbase !is null)
	{
		// musl: reject positions that would overflow when adjusted
		// (written as pos > max - pending so a negative pos cannot
		// overflow the subtraction)
		if (pos > off_t.max - (*pwpos - *pwbase))
		{
			errno = EOVERFLOW;
			return -1;
		}
		pos += *pwpos - *pwbase;
	}

	return cast(c_long)pos;
}
