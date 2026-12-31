module stdlib.err;

// err/warn family (BSD <err.h>): formatted diagnostics on stderr, each
// line prefixed with the program name from getprogname()
// (stdlib/progname.d):
//
//   warnx(fmt, ...)   "<progname>: <fmt>\n"
//   warn(fmt, ...)    "<progname>: <fmt>: <strerror(errno)>\n"
//   errx(fmt, ...)    warnx, then exit(1)
//   err(fmt, ...)     warn, then exit(1)
//
// plus the va_list variants vwarnx/vwarn/verrx/verr. Unlike upstream BSD
// err(eval, fmt, ...), these take no exit-status argument: err/errx always
// exit with status 1.
//
// The line is built from several stdio calls on the shared stderr stream,
// so - like the rest of butterlibc - this is not thread-safe. err/errx
// leave through exit(), which flushes stdio, so the message is not lost.
//
// Depends on vfprintf/fputs, which are only implemented for Linux_Musl (the
// else branches in stdio/ are silent stubs); reject other configurations
// loudly like stdio/perror.d does.

version (Linux_Musl)
{
	import stdio : stderr, vfprintf, fputs;
	// Wildcard import on purpose: LDC looks up __va_list_tag in this
	// module's scope to define the C-variadic functions below, and a
	// selective import of only va_list/va_start/va_end does not provide it.
	import stdarg;
	import string : strerror;
	import errno : __errno_location;
	import stdlib : exit;
	import stdlib.progname : getprogname;

	// Shared body of the whole family. D linkage and private so no C
	// symbol is emitted for it (getopt.d's __getopt_long pattern). Prints
	// "<progname>: <fmt>" to stderr, plus ": <strerror(errno)>" when
	// with_errno is set, then "\n". errno is read up front so a clobbering
	// stdio call cannot change the reported error. The "<progname>: "
	// prefix is printed unconditionally, like BSD's vwarn/vwarnx, so
	// warnx(null) prints "<progname>: \n"; a null fmt only skips the message
	// part (and, for warn, the extra ": " before strerror).
	private void __vwarn(const char* fmt, va_list ap, bool with_errno) @nogc nothrow
	{
		const int e = *__errno_location();
		fputs(getprogname(), stderr);
		fputs(": ", stderr);
		if (fmt !is null)
		{
			vfprintf(stderr, fmt, ap);
			if (with_errno)
				fputs(": ", stderr);
		}
		if (with_errno)
			fputs(strerror(e), stderr);
		fputs("\n", stderr);
	}

	extern(C):
	@nogc:
	nothrow:

	/// Print "<progname>: <fmt>\n" to stderr.
	void vwarnx(const char* fmt, va_list ap)
	{
		__vwarn(fmt, ap, false);
	}

	/// Print "<progname>: <fmt>: <strerror(errno)>\n" to stderr.
	void vwarn(const char* fmt, va_list ap)
	{
		__vwarn(fmt, ap, true);
	}

	/// vwarnx, then exit(1).
	void verrx(const char* fmt, va_list ap)
	{
		__vwarn(fmt, ap, false);
		exit(1);
	}

	/// vwarn, then exit(1).
	void verr(const char* fmt, va_list ap)
	{
		__vwarn(fmt, ap, true);
		exit(1);
	}

	/// Print "<progname>: <fmt>\n" to stderr.
	void warnx(const char* fmt, ...)
	{
		va_list ap;
		va_start(ap, fmt);
		__vwarn(fmt, ap, false);
		va_end(ap);
	}

	/// Print "<progname>: <fmt>: <strerror(errno)>\n" to stderr.
	void warn(const char* fmt, ...)
	{
		va_list ap;
		va_start(ap, fmt);
		__vwarn(fmt, ap, true);
		va_end(ap);
	}

	/// warnx, then exit(1).
	void errx(const char* fmt, ...)
	{
		va_list ap;
		va_start(ap, fmt);
		__vwarn(fmt, ap, false);
		va_end(ap);
		exit(1);
	}

	/// warn, then exit(1).
	void err(const char* fmt, ...)
	{
		va_list ap;
		va_start(ap, fmt);
		__vwarn(fmt, ap, true);
		va_end(ap);
		exit(1);
	}
}
else
{
	static assert(false, "stdlib.err: the err/warn family is only implemented for Linux_Musl");
}
