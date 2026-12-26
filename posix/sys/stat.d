module posix.sys.stat;

version (Linux_Musl):
extern (C):
@system:
nothrow:
@nogc:

import errno : errno;
import posix.signal : timespec;
import sys.linux.syscalls : SYS, syscall;

// stat/fstat/lstat implementation for Linux_Musl.
//
// stat_t mirrors musl's <sys/stat.h> struct stat field for field: consumers
// are C programs compiled against musl headers that link only against this
// library, so the layout must match musl exactly. It is named stat_t (not
// stat) because D does not allow a struct and a function to share a name in
// one module; druntime's core.sys.posix.sys.stat uses the same convention.
//
// Only X86_64 and AArch64 are supported: on any other target this module
// does not compile (stat_t is undefined), so the functions have no
// fallback path.
//
// x86_64: musl arch/x86_64/bits/stat.h, layout-identical to the kernel's
// arch/x86/include/uapi/asm/stat.h that the stat/fstat/lstat syscalls write.
version (X86_64)
{
	import posix.sys.types : dev_t, ino_t, nlink_t, mode_t, uid_t, gid_t, off_t, blksize_t, blkcnt_t;

	struct stat_t
	{
		dev_t     st_dev;      // 0
		ino_t     st_ino;      // 8
		nlink_t   st_nlink;    // 16
		mode_t    st_mode;     // 24
		uid_t     st_uid;      // 28
		gid_t     st_gid;      // 32
		uint      __pad0;      // 36
		dev_t     st_rdev;     // 40
		off_t     st_size;     // 48
		blksize_t st_blksize;  // 56
		blkcnt_t  st_blocks;   // 64
		timespec  st_atim;     // 72
		timespec  st_mtim;     // 88
		timespec  st_ctim;     // 104
		long[3]   __unused;    // 120
	}
	static assert(stat_t.sizeof == 144);
	static assert(stat_t.st_mode.offsetof == 24);
	static assert(stat_t.st_size.offsetof == 48);
	static assert(stat_t.st_atim.offsetof == 72);
}
else version (AArch64)
{
	import posix.sys.types : dev_t, ino_t, mode_t, uid_t, gid_t, off_t, blkcnt_t;

	// aarch64 uses the kernel's asm-generic struct stat
	// (include/uapi/asm-generic/stat.h), which musl's arch/aarch64/bits/stat.h
	// mirrors. Unlike x86_64 musl, nlink_t and blksize_t are 32-bit here, so
	// those two fields use explicit types instead of the posix.sys.types
	// aliases (which match x86_64 musl).
	struct stat_t
	{
		dev_t     st_dev;      // 0
		ino_t     st_ino;      // 8
		mode_t    st_mode;     // 16
		uint      st_nlink;    // 20
		uid_t     st_uid;      // 24
		gid_t     st_gid;      // 28
		dev_t     st_rdev;     // 32
		ulong     __pad1;      // 40
		off_t     st_size;     // 48
		int       st_blksize;  // 56
		int       __pad2;      // 60
		blkcnt_t  st_blocks;   // 64
		timespec  st_atim;     // 72
		timespec  st_mtim;     // 88
		timespec  st_ctim;     // 104
		uint[2]   __unused;    // 120
	}
	static assert(stat_t.sizeof == 128);
	static assert(stat_t.st_size.offsetof == 48);
}

// stat implementation for Linux_Musl
int stat(const char* path, stat_t* st)
{
	long r;
	version (X86_64)
	{
		r = syscall(SYS.stat, cast(long)path, cast(long)st);
	}
	else version (AArch64)
	{
		// aarch64 has no stat(2) in the asm-generic syscall table; like
		// open.d goes through openat, stat goes through newfstatat with
		// AT_FDCWD (-100) and flags 0
		r = syscall(SYS.newfstatat, cast(long)(-100) /*AT_FDCWD*/, cast(long)path, cast(long)st, cast(long)0);
	}
	if (r < 0)
	{
		errno = cast(int)(-r);
		return -1;
	}
	return cast(int)r;
}

// fstat implementation for Linux_Musl (SYS.fstat exists on both arches)
int fstat(int fd, stat_t* st)
{
	long r = syscall(SYS.fstat, cast(long)fd, cast(long)st);
	if (r < 0)
	{
		errno = cast(int)(-r);
		return -1;
	}
	return cast(int)r;
}

// lstat implementation for Linux_Musl
int lstat(const char* path, stat_t* st)
{
	long r;
	version (X86_64)
	{
		r = syscall(SYS.lstat, cast(long)path, cast(long)st);
	}
	else version (AArch64)
	{
		// newfstatat with AT_SYMLINK_NOFOLLOW (0x100) does not follow the
		// final symlink, which is what lstat(2) means
		r = syscall(SYS.newfstatat, cast(long)(-100) /*AT_FDCWD*/, cast(long)path, cast(long)st, cast(long)0x100 /*AT_SYMLINK_NOFOLLOW*/);
	}
	if (r < 0)
	{
		errno = cast(int)(-r);
		return -1;
	}
	return cast(int)r;
}
