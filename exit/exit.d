module exit.exit;

import sys.linux.syscalls;
import stdio.fflush : __stdio_cleanup;

extern(C):
@nogc:
nothrow:

// exit(): flush pending stdio output, then terminate via exit_group(2).
// Follows musl exit.c / NetBSD exit.c which call __stdio_exit/__cleanup.
void exit(int status)
{
	__stdio_cleanup();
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
