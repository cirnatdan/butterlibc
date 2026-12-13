module exit.exit;

import sys.linux.syscalls;

extern(C):
@nogc:
nothrow:

// exit(): terminate via exit_group(2).
// TODO: call __stdio_cleanup() here once stdio streams (PR #20) land,
// matching musl exit.c / NetBSD exit.c which flush stdio in exit().
void exit(int status)
{
	syscall(SYS.exit_group, cast(long)status);
	// noreturn: if syscall returns, loop
	for (;;) {}
}

// _Exit: terminate without cleanup (C99)
extern(C) void _Exit(int status)
{
	syscall(SYS.exit_group, cast(long)status);
	for (;;) {}
}
