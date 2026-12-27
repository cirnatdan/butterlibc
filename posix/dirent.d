module posix.dirent;

// Only X86_64 and AArch64 are supported targets: the Makefile has no other
// ARCH entries and syscall() (sys/linux/syscalls.d) executes syscalls only
// for those two, returning -1 elsewhere, which this wrapper would report as
// a bogus errno. Like posix/getcwd.d, this module does not compile on other
// targets instead of falling back.
version (Linux_Musl)
{
	version (X86_64)
	{
	}
	else version (AArch64)
	{
	}
	else
		static assert(0, "posix.dirent: only X86_64 and AArch64 are supported targets");
}

version (Linux_Musl):
extern (C):
@system:

import errno : errno, ENOENT;
import stdlib : malloc, realloc, free, qsort, _compare_fp_t;
import string : strcmp, memcpy;
import posix.sys.open : open;
import posix.sys.types : ino_t, off_t;
import sys.linux.syscalls : SYS, syscall;

// dirent implementation for Linux_Musl.
//
// struct dirent mirrors musl's <dirent.h> (bits/dirent.h) field for field:
// consumers are C programs compiled against musl headers that link only
// against this library, so the layout must match musl exactly. The layout
// is also identical to the kernel's struct linux_dirent64 that the
// getdents64 syscall writes (fs/readdir.c), so readdir() can hand out
// pointers into the getdents64 buffer directly. ino_t/off_t are ulong/long
// on both supported arches (musl alltypes.h: unsigned _Int64 / _Int64).
struct dirent
{
	ino_t     d_ino;      // 0
	off_t     d_off;      // 8
	ushort    d_reclen;   // 16
	ubyte     d_type;     // 18
	char[256] d_name;     // 19
}
static assert(dirent.sizeof == 280);
static assert(dirent.d_reclen.offsetof == 16);
static assert(dirent.d_type.offsetof == 18);
static assert(dirent.d_name.offsetof == 19);

// scandir callback types, placed outside the nothrow/@nogc region below so
// the callbacks are not constrained (same convention as stdlib's
// _compare_fp_t in stdlib/package.d); the implementations cast them to
// nothrow/@nogc views at the call sites (the qsort.d pattern).
alias dirent_filter_fn = int function(const dirent*);
alias dirent_compar_fn = int function(const dirent**, const dirent**);

nothrow:
@nogc:

// DIR is opaque to consumers (musl's struct __dirstream); only this module
// touches the fields. buf holds the raw getdents64 records; pos/end delimit
// the unreturned entries; eof latches the end-of-directory condition (the
// kernel returned 0, or ENOENT for a removed directory) so readdir() stops
// re-issuing the syscall.
struct DIR
{
	int    fd;
	ubyte* buf;
	size_t pos;
	size_t end;
	bool   eof;
}

// getdents64 buffer size per opendir() (musl uses 2048; a larger buffer
// means fewer refills for big directories)
enum size_t DIR_BUF_SIZE = 32 * 1024;

// open(2) flags from the kernel UAPI and musl <bits/fcntl.h>. O_DIRECTORY
// is arch-dependent: x86_64 uses asm-generic/fcntl.h (00200000 octal =
// 0x10000), while arm64 overrides it in arch/arm64/include/uapi/asm/fcntl.h
// with (1 << 14) = 0x4000 "for AArch32 (compat) support" - 0x10000 is
// O_DIRECT there, so a single value would open directories with the direct
// I/O hint instead of validating them. O_CLOEXEC is 02000000 octal =
// 0x80000 on both arches (asm-generic; arm64 does not override it).
// Private so they do not clash with the O_* enums in stdio/package.d for
// consumers importing both.
version (X86_64)
{
	private enum int O_DIRECTORY = 0x10000;
}
else version (AArch64)
{
	private enum int O_DIRECTORY = 0x4000;
}
private enum int O_RDONLY = 0;
private enum int O_CLOEXEC = 0x80000;

// opendir implementation for Linux_Musl.
//
// Opens path with O_RDONLY|O_DIRECTORY|O_CLOEXEC like musl's opendir()
// (src/dirent/opendir.c): the kernel rejects non-directories with ENOTDIR,
// and O_CLOEXEC sets FD_CLOEXEC, which POSIX requires on the directory
// descriptor so it does not leak into an exec'd program. Mallocs the DIR
// plus its getdents64 buffer. Returns null with errno set on failure:
// open() sets errno itself, malloc() sets ENOMEM. When an allocation fails
// after a successful open, the fd is closed again through the raw syscall,
// which does not touch errno, so the original errno survives the cleanup.
DIR* opendir(const char* path)
{
	int fd = open(path, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
	if (fd < 0)
		return null;
	DIR* d = cast(DIR*)malloc(DIR.sizeof);
	if (d is null)
	{
		syscall(SYS.close, cast(long)fd);
		return null;
	}
	d.buf = cast(ubyte*)malloc(DIR_BUF_SIZE);
	if (d.buf is null)
	{
		free(d);
		syscall(SYS.close, cast(long)fd);
		return null;
	}
	d.fd = fd;
	d.pos = 0;
	d.end = 0;
	d.eof = false;
	return d;
}

// readdir implementation for Linux_Musl.
//
// Returns a pointer into the DIR's own buffer (like musl), valid until the
// next readdir()/closedir() on the same DIR; scandir() therefore copies
// each entry it keeps. Advances by d_reclen and refills the buffer with
// getdents64 when exhausted. Returns null at end of directory with errno
// unchanged (callers use the POSIX idiom of zeroing errno first to tell
// EOF from error) or on error with errno set. Like musl's readdir()
// (src/dirent/readdir.c: "if (len < 0 && len != -ENOENT) errno = -len;"),
// ENOENT from getdents64 is treated as end-of-directory, not an error:
// the kernel returns it when the directory was removed while still open.
dirent* readdir(DIR* d)
{
	if (d.pos >= d.end)
	{
		if (d.eof)
			return null;
		long r = syscall(SYS.getdents64, cast(long)d.fd, cast(long)d.buf, cast(long)DIR_BUF_SIZE);
		if (r < 0)
		{
			if (cast(int)(-r) == ENOENT)
				d.eof = true;
			else
				errno = cast(int)(-r);
			return null;
		}
		if (r == 0)
		{
			d.eof = true;
			return null;
		}
		d.pos = 0;
		d.end = cast(size_t)r;
	}
	dirent* de = cast(dirent*)(d.buf + d.pos);
	d.pos += de.d_reclen;
	return de;
}

// closedir implementation for Linux_Musl. close(2) goes through the raw
// syscall because the posix close() wrapper is not implemented yet (the
// same reason tests/test_stat.d calls SYS.close directly). The DIR and its
// buffer are freed even when close(2) fails, like musl.
int closedir(DIR* d)
{
	long r = syscall(SYS.close, cast(long)d.fd);
	free(d.buf);
	free(d);
	if (r < 0)
	{
		errno = cast(int)(-r);
		return -1;
	}
	return 0;
}

// scandir implementation for Linux_Musl, following musl's
// src/dirent/scandir.c: every entry passing filter is copied into its own
// malloc'd block of d_reclen bytes (the readdir buffer is reused by the
// next call), the pointer array grows by doubling, and qsort runs only
// when compar is non-null. Returns the entry count with *namelist set, or
// -1 with errno set on failure (opendir/readdir/malloc); on failure every
// allocation made so far is freed. Like musl's src/dirent/scandir.c, the
// caller's errno is saved on entry and restored on success: the loop must
// zero errno to tell readdir's EOF from an error, but neither the compar
// callback nor the caller may observe that zero ("cmp() and caller must
// not observe that errno was set to 0").
int scandir(const char* dir, dirent*** namelist, dirent_filter_fn filter, dirent_compar_fn compar)
{
	DIR* d = opendir(dir);
	if (d is null)
		return -1;
	int entryErrno = errno;
	dirent** names = null;
	size_t cnt = 0;
	size_t cap = 0;
	// nothrow/@nogc view of filter so it can be called from this nothrow
	// @nogc function (qsort.d does the same for its comparator)
	alias FilterNT = extern(C) @nogc nothrow int function(const dirent*);
	FilterNT filterNT = cast(FilterNT)filter;
	for (;;)
	{
		errno = 0;
		dirent* de = readdir(d);
		if (de is null)
			break; // EOF (errno still 0) or error (errno set), checked below
		if (filterNT !is null && !filterNT(de))
			continue;
		if (cnt >= cap)
		{
			size_t newCap = cap == 0 ? 16 : cap * 2;
			dirent** tmp = cast(dirent**)realloc(names, newCap * (dirent*).sizeof);
			if (tmp is null)
				break; // realloc() already set errno = ENOMEM
			names = tmp;
			cap = newCap;
		}
		dirent* copy = cast(dirent*)malloc(de.d_reclen);
		if (copy is null)
			break; // malloc() already set errno = ENOMEM
		memcpy(copy, de, de.d_reclen);
		names[cnt++] = copy;
	}
	int savedErrno = errno;
	closedir(d);
	if (savedErrno != 0)
	{
		for (size_t i = 0; i < cnt; i++)
			free(names[i]);
		free(names);
		errno = savedErrno;
		return -1;
	}
	errno = entryErrno; // success: restore the caller's errno before qsort
	if (compar !is null && cnt > 1)
		qsort(names, cnt, (dirent*).sizeof, cast(_compare_fp_t)compar);
	*namelist = names;
	return cast(int)cnt;
}

// alphasort implementation for Linux_Musl: strcmp on d_name. musl uses
// strcoll(3); this library has no locale collation, so the bytewise
// strcmp order is used, which is strcoll's order in the C locale.
int alphasort(const dirent** a, const dirent** b)
{
	return strcmp((*a).d_name.ptr, (*b).d_name.ptr);
}
