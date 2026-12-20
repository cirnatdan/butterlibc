module stdlib.abort;

import sys.linux.syscalls;
import exit.exit : _Exit;
import signal : SIGABRT;

extern(C):
@nogc:
nothrow:

// abort(): raise SIGABRT via kill(getpid(), SIGABRT). If the signal is
// blocked or ignored and the process survives, fall back to _Exit(134)
// (128 + SIGABRT). Matches musl abort.c at this level for our
// single-threaded, no-signal-handler model.
noreturn abort()
{
	long pid = syscall(SYS.getpid, cast(long)0);
	if (pid > 0)
		syscall(SYS.kill, pid, cast(long)SIGABRT);
	_Exit(134);
	for (;;) {}
}
