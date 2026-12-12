module stdio.fopen;

import stdio;
import stdio.__fopen_read;
import stdio.__stdio_write;
import stdio.__stdio_close;
import posix.sys.open;
import posix.sys.types : off_t;

extern(C):
@nogc:
nothrow:

// static pool of FILE structs (no malloc available)
enum MAX_FOPEN = 8;
__gshared FILE[MAX_FOPEN] fopen_pool;
private __gshared ubyte[MAX_FOPEN][BUFSIZ + UNGET] fopen_bufs;
__gshared bool[MAX_FOPEN] fopen_used;

FILE* fopen(scope const char* filename, scope const char* mode)
{
	if (filename is null || mode is null) return null;

	int flags;
	bool plus = false;
	switch (mode[0])
	{
		case 'r':
			flags = O_RDONLY;
			break;
		case 'w':
			flags = O_WRONLY | O_CREAT | O_TRUNC;
			break;
		case 'a':
			flags = O_WRONLY | O_CREAT | O_APPEND;
			break;
		default:
			return null;
	}
	for (size_t i = 1; mode[i]; i++)
	{
		if (mode[i] == '+')
		{
			plus = true;
			flags = (flags & ~(O_RDONLY | O_WRONLY)) | O_RDWR;
			break;
		}
	}

	int fd = open(filename, flags, 420); // 0644 octal
	if (fd < 0) return null;

	int slot = -1;
	for (int i = 0; i < MAX_FOPEN; i++)
	{
		if (!fopen_used[i]) { slot = i; break; }
	}
	if (slot < 0)
	{
		import sys.linux.syscalls : syscall, SYS;
		syscall(SYS.close, fd);
		return null;
	}

	fopen_used[slot] = true;
	FILE* f = &fopen_pool[slot];
	ubyte* p = cast(ubyte*)f;
	for (size_t i = 0; i < FILE.sizeof; i++) p[i] = 0;

	auto pbuf = cast(ubyte**)&f.buf;
	*pbuf = cast(ubyte*)fopen_bufs[slot].ptr + UNGET;
	auto pbuf_size = cast(size_t*)&f.buf_size;
	*pbuf_size = 0; // unbuffered: __stdio_read reads directly into caller buffer
	auto pfd = cast(int*)&f.fd;
	*pfd = fd;
	uint fl = F_PERM;
	if (!plus && mode[0] == 'r')
		fl |= F_NOWR;
	else if (!plus && mode[0] != 'r')
		fl |= F_NORD;
	auto pflags = cast(uint*)&f.flags;
	*pflags = fl;

	if (mode[0] == 'r' || plus)
	{
		auto pread = cast(typeof(f.read)*)&f.read;
		*pread = &__fopen_read;
		auto prpos = cast(ubyte**)&f.rpos;
		*prpos = *pbuf + BUFSIZ;
		auto prend = cast(ubyte**)&f.rend;
		*prend = *pbuf + BUFSIZ;
	}
	if (mode[0] != 'r' || plus)
	{
		auto pwrite = cast(typeof(f.write)*)&f.write;
		*pwrite = &__stdio_write;
		auto pwbase = cast(ubyte**)&f.wbase;
		*pwbase = *pbuf;
		auto pwpos = cast(ubyte**)&f.wpos;
		*pwpos = *pbuf;
		auto pwend = cast(ubyte**)&f.wend;
		*pwend = *pbuf + BUFSIZ;
		auto plbf = cast(int*)&f.lbf;
		*plbf = -1;
	}
	auto pseek = cast(typeof(f.seek)*)&f.seek;
	*pseek = null;
	auto pclose = cast(typeof(f.close)*)&f.close;
	*pclose = &__stdio_close;
	auto plock = cast(int*)&f.lock;
	*plock = -1;

	return f;
}
