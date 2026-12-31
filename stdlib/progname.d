module stdlib.progname;

// getprogname()/setprogname() (BSD <stdlib.h>) and the __progname global
// (glibc/NetBSD convention): the program name printed by the err/warn
// family (stdlib/err.d) and other diagnostics.
//
// The default name is the basename of argv[0]. __init_tls (tls.d) only
// stores the argv[0] pointer in __argv0, keeping string handling out of
// the low-level startup code; getprogname() derives the basename lazily on
// its first call and caches it in __progname. setprogname() overrides the
// name at any time, storing the basename of a non-null argument (BSD
// semantics, like NetBSD crt0 calling setprogname(argv[0])); passing null
// clears the override so the argv[0] basename applies again.
//
// __argv0 only exists under version (Linux_Musl) (it is defined in tls.d),
// so this module is only implemented there; reject other configurations
// loudly like stdio/perror.d does.

version (Linux_Musl)
{
	// Basename of s: everything after the last '/', or s itself when it
	// contains no '/'. Shared by getprogname() and setprogname() so both
	// store the same form (man netbsd.org/setprogname.3). D linkage and
	// private so no C symbol is emitted for it (getopt.d's __getopt_long
	// pattern): a C "basename" export would clash with POSIX libgen's
	// basename().
	private const(char)* __basename(const char* s) @nogc nothrow
	{
		const(char)* base = s;
		for (const(char)* p = s; *p != '\0'; p++)
			if (*p == '/')
				base = p + 1;
		return base;
	}

	extern(C):
	@nogc:
	nothrow:

	// argv[0] from the initial stack; defined in tls.d and assigned by
	// __init_tls alongside environ. Null when the program was not started
	// via butterlibc's crt0 (e.g. a foreign crt0 loading libbutterc.so).
	extern __gshared const(char)* __argv0;

	/// Program name global: the basename of argv[0], filled in lazily by
	/// getprogname(), or the basename of whatever setprogname() stored.
	/// Null until one of them runs. Exported like glibc's __progname so C
	/// consumers can read it directly. Not thread-safe, like the rest of
	/// butterlibc.
	__gshared char* __progname;

	/// Return the program name: the setprogname() value if set, otherwise
	/// the basename of argv[0] (cached in __progname). Never null: falls
	/// back to "" when argv[0] is unavailable.
	const(char)* getprogname()
	{
		if (__progname is null)
		{
			const(char)* name = __argv0;
			if (name is null || *name == '\0')
				__progname = cast(char*)"";
			else
				__progname = cast(char*)__basename(name);
		}
		return __progname;
	}

	/// Set the program name returned by getprogname() and exposed through
	/// __progname. A non-null argument is stored as its basename, not the
	/// full path, and as-is (not copied) - BSD semantics. null clears the
	/// override so getprogname() derives the argv[0] basename again.
	void setprogname(const char* name)
	{
		__progname = name is null ? null : cast(char*)__basename(name);
	}
}
else
{
	static assert(false, "stdlib.progname: getprogname/setprogname are only implemented for Linux_Musl");
}
