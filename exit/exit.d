module exit.exit;

import sys.linux.syscalls;

extern(C):
@nogc:
nothrow:

// Minimal exit(): terminate the process via exit_group(2).
// When stdio streams are available, __stdio_cleanup should be
// called here before the syscall (see musl exit.c / NetBSD exit.c).
void exit(int status)
{
	syscall(SYS.exit_group, cast(long)status);
	// noreturn: if syscall returns, loop
	for (;;) {}
}

// _Exit: same as exit without cleanup (C99)
extern(C) void _Exit(int status)
{
	exit(status);
}
