module stdlib.getopt;

// getopt(), getopt_long(), getopt_long_only(): POSIX/GNU command-line option
// parsing, written fresh in D to match musl (src/misc/getopt.c,
// src/misc/getopt_long.c, include/getopt.h; musl is MIT licensed).
//
// Deliberate differences from musl:
// - Option characters are single bytes. musl decodes multibyte characters
//   with mbtowc(); this follows NetBSD's byte-based getopt instead, which
//   behaves identically for all ASCII options.
// - No GNU argument permutation: scanning stops at the first non-option
//   argument (POSIX behaviour). An optstring starting with '-' still
//   returns each non-option as option character 1 with optarg set, and a
//   leading '+' is accepted and skipped.
// - The glibc "W;" optstring extension is not supported.
// - Error messages go out through fprintf(stderr, ...) instead of musl's
//   fputs/fwrite/putc helper; the printed text is the same.
//
// This module is the single definition site for optarg/optind/opterr/optopt
// and the musl-internal __optpos/__optreset/__getopt_msg. posix/unistd.d
// declares the same symbols extern, the way <unistd.h> declares getopt()
// while the definition lives in the C library.

import stdio : stderr, fprintf;
import string : strlen;

// Shared body of getopt_long()/getopt_long_only(). D linkage and private so
// no C symbol is emitted for it (musl's helper is static).
private int __getopt_long(int argc, const scope char** argv, scope char* optstring,
	const scope option* longopts, int* idx, int longonly) @nogc nothrow
{
	if (!optind || __optreset)
	{
		__optreset = 0;
		__optpos = 0;
		optind = 1;
	}

	if (optind >= argc || !argv[optind])
		return -1;

	optarg = null;

	if (longopts !is null && argv[optind][0] == '-' &&
		((longonly && argv[optind][1] && argv[optind][1] != '-') ||
		(argv[optind][1] == '-' && argv[optind][2])))
	{
		const int lead = (optstring[0] == '+' || optstring[0] == '-') ? 1 : 0;
		const int colon = optstring[lead] == ':';
		int i, cnt, match;
		char* arg = null;
		char* opt;
		// musl types these char* because its argv elements are char*; the
		// strings are only read here.
		char* start = cast(char*)argv[optind] + 1;

		for (cnt = i = 0; longopts[i].name !is null; i++)
		{
			const(char)* name = longopts[i].name;
			opt = start;
			if (*opt == '-')
				opt++;
			while (*opt && *opt != '=' && *opt == *name)
			{
				name++;
				opt++;
			}
			if (*opt && *opt != '=')
				continue;
			arg = opt;
			match = i;
			if (!*name)
			{
				// an exact match wins over any prefix candidates
				cnt = 1;
				break;
			}
			cnt++;
		}
		if (cnt == 1 && longonly && arg - start == 1)
		{
			// A single-dash single character that also appears in optstring
			// stays a short option. musl compares against one multibyte
			// character (mblen); one byte is the equivalent here.
			const int l = cast(int)(arg - start);
			for (i = 0; optstring[i]; i++)
			{
				int j = 0;
				while (j < l && start[j] == optstring[i + j])
					j++;
				if (j == l)
				{
					cnt++;
					break;
				}
			}
		}
		if (cnt == 1)
		{
			i = match;
			opt = arg;
			optind++;
			if (*opt == '=')
			{
				if (!longopts[i].has_arg)
				{
					optopt = longopts[i].val;
					if (colon || !opterr)
						return '?';
					__getopt_msg(argv[0], ": option does not take an argument: ",
						longopts[i].name, strlen(longopts[i].name));
					return '?';
				}
				optarg = opt + 1;
			}
			else if (longopts[i].has_arg == required_argument)
			{
				// argv[argc] reads as null, as C guarantees for main()'s argv
				optarg = cast(char*)argv[optind];
				if (optarg is null)
				{
					optopt = longopts[i].val;
					if (colon)
						return ':';
					if (!opterr)
						return '?';
					__getopt_msg(argv[0], ": option requires an argument: ",
						longopts[i].name, strlen(longopts[i].name));
					return '?';
				}
				optind++;
			}
			if (idx !is null)
				*idx = i;
			if (longopts[i].flag !is null)
			{
				// C's const struct option* is shallow, so musl can write
				// through flag; D's const is transitive and needs the cast.
				*cast(int*)longopts[i].flag = longopts[i].val;
				return 0;
			}
			return longopts[i].val;
		}
		if (argv[optind][1] == '-')
		{
			optopt = 0;
			if (!colon && opterr)
			{
				const(char)* msg = ": unrecognized option: ";
				if (cnt)
					msg = ": option is ambiguous: ";
				__getopt_msg(argv[0], msg, argv[optind] + 2,
					strlen(argv[optind] + 2));
			}
			optind++;
			return '?';
		}
		// unmatched single-dash argument in long-only mode: fall through and
		// let getopt() retry it as short options
	}
	return getopt(argc, argv, optstring);
}

extern(C):
@nogc:
nothrow:

__gshared char* optarg;
__gshared int optind = 1;
__gshared int opterr = 1;
__gshared int optopt;
__gshared int __optpos;
__gshared int __optreset = 0;

/// <getopt.h> has_arg values for struct option.
enum no_argument       = 0;
enum required_argument = 1;
enum optional_argument = 2;

/// <getopt.h> long option table entry. The table is terminated by an entry
/// with a null name (an all-zero entry), as in C.
struct option
{
	const(char)* name;
	int has_arg;
	int* flag;
	int val;
}

/// musl's __getopt_msg(): write a, b, then l bytes of c, then a newline to
/// stderr.
void __getopt_msg(const char* a, const char* b, const char* c, size_t l)
{
	// %.*s stops at a NUL within the l bytes where musl's fwrite would
	// print it; every call site passes either a single option character or
	// a NUL-terminated name with l == strlen(name), so the output is the
	// same.
	fprintf(stderr, "%s%s%.*s\n", a, b, cast(int)l, c);
}

/// POSIX getopt(): short options with "-abc" clustering, "-" and "--"
/// terminators. Returns the option character, '?' for an unrecognized
/// option or a missing argument (':' for a missing argument when optstring
/// starts with ':'), 1 for a non-option argument when optstring starts with
/// '-', and -1 when option processing is finished.
int getopt(int argc, const scope char** argv, scope char* optstring)
{
	int i;
	char c, d;
	char* optchar;

	if (!optind || __optreset)
	{
		__optreset = 0;
		__optpos = 0;
		optind = 1;
	}

	if (optind >= argc || !argv[optind])
		return -1;

	if (argv[optind][0] != '-')
	{
		if (optstring[0] == '-')
		{
			optarg = cast(char*)argv[optind++];
			return 1;
		}
		return -1;
	}

	if (!argv[optind][1])
		return -1;

	if (argv[optind][1] == '-' && !argv[optind][2])
	{
		optind++;
		return -1;
	}

	if (!__optpos)
		__optpos++;
	c = argv[optind][__optpos];
	optchar = cast(char*)argv[optind] + __optpos;
	__optpos++;

	if (!argv[optind][__optpos])
	{
		optind++;
		__optpos = 0;
	}

	if (optstring[0] == '-' || optstring[0] == '+')
		optstring++;

	// scan optstring for c; i ends up just past the match
	i = 0;
	d = 0;
	do
	{
		d = optstring[i];
		i++;
	} while (d && d != c);

	if (d != c || c == ':')
	{
		optopt = c;
		if (optstring[0] != ':' && opterr)
			__getopt_msg(argv[0], ": unrecognized option: ", optchar, 1);
		return '?';
	}
	if (optstring[i] == ':')
	{
		optarg = null;
		if (optstring[i + 1] != ':' || __optpos)
		{
			optarg = cast(char*)argv[optind++];
			if (__optpos)
				optarg += __optpos;
			__optpos = 0;
		}
		if (optind > argc)
		{
			optopt = c;
			if (optstring[0] == ':')
				return ':';
			if (opterr)
				__getopt_msg(argv[0], ": option requires an argument: ",
					optchar, 1);
			return '?';
		}
	}
	return c;
}

/// GNU getopt_long(): like getopt(), plus "--name", "--name=value" and
/// "--name value" long options from the longopts table (unambiguous
/// abbreviations are accepted, as in musl/glibc). When a matched entry has
/// a non-null flag, *flag is set to val and 0 is returned; otherwise val is
/// returned. idx, when non-null, receives the matched table index.
int getopt_long(int argc, const scope char** argv, scope char* optstring,
	const scope option* longopts, int* idx)
{
	return __getopt_long(argc, argv, optstring, longopts, idx, 0);
}

/// GNU getopt_long_only(): like getopt_long(), but single-dash arguments
/// ("-name") are also matched against the long option table. A single
/// character that is a valid short option stays a short option.
int getopt_long_only(int argc, const scope char** argv, scope char* optstring,
	const scope option* longopts, int* idx)
{
	return __getopt_long(argc, argv, optstring, longopts, idx, 1);
}
