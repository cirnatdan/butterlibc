module stdio.fseek;

import stdio;
import config : c_long;
import errno : errno, EBADF, EINVAL, EOVERFLOW, ESPIPE;
import posix.sys.types : off_t;

extern(C):
@nogc:
nothrow:

// musl __fseeko_unlocked, adapted to this libc's FILE buffer model:
// rpos..rend holds unread read-ahead data (fd offset is ahead of the
// logical position) and wbase..wpos holds pending write data that has
// not been pushed to the fd yet.
int fseek(FILE* stream, c_long offset, int whence)
{
	if (stream is null)
	{
		errno = EBADF;
		return -1;
	}
	if (whence != SEEK_SET && whence != SEEK_CUR && whence != SEEK_END)
	{
		errno = EINVAL;
		return -1;
	}

	auto pflags = cast(uint*)&stream.flags;
	auto prpos = cast(ubyte**)&stream.rpos;
	auto prend = cast(ubyte**)&stream.rend;
	auto pwpos = cast(ubyte**)&stream.wpos;
	auto pwbase = cast(ubyte**)&stream.wbase;
	auto pwend = cast(ubyte**)&stream.wend;
	auto pwrite = cast(typeof(stream.write)*)&stream.write;
	// the seek field is declared without @nogc/nothrow in the FILE struct;
	// cast it like fclose.d does for the close field
	auto pseek = cast(off_t function(FILE*, off_t, int) @nogc nothrow*)&stream.seek;

	off_t off = offset;

	// A relative seek must account for unread read-ahead data: the fd
	// offset is ahead of the logical position by rend - rpos.
	if (whence == SEEK_CUR && *prend !is null)
	{
		// musl: reject offsets that would underflow when adjusted
		if (off < off_t.min + (*prend - *prpos))
		{
			errno = EOVERFLOW;
			return -1;
		}
		off -= *prend - *prpos;
	}

	// Flush pending write data so the fd offset matches the logical
	// position before seeking. __stdio_write nulls the write window on
	// error, which is how failure is detected here.
	if (*pwpos != *pwbase && *pwrite !is null)
	{
		(*pwrite)(stream, null, 0);
		if (*pwpos is null)
		{
			// write error: POSIX requires the error indicator set
			*pflags = *pflags | F_ERR;
			return -1;
		}
	}

	// leave writing mode
	*pwpos = *pwbase = *pwend = null;

	if (*pseek is null)
	{
		errno = ESPIPE;
		return -1;
	}

	// __stdio_seek returns the raw lseek result: negative is -errno
	// (ESPIPE for pipes and other unseekable fds). Like musl and glibc,
	// a pure seek failure sets errno only — the stream error indicator
	// is reserved for read/write errors (POSIX fseek).
	off_t pos = (*pseek)(stream, off, whence);
	if (pos < 0)
	{
		errno = cast(int)(-pos);
		return -1;
	}

	// seek succeeded: discard the read buffer and clear EOF
	*prpos = *prend = null;
	*pflags = *pflags & ~F_EOF;
	return 0;
}
