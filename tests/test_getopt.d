import stdio.printf;
import string : strncmp;
import stdlib.getopt : getopt, getopt_long, getopt_long_only, option,
	no_argument, required_argument, optional_argument,
	optarg, optind, opterr, optopt;

// `assert` is a D keyword, so module exit.assert cannot be imported;
// declared here like in the other test files
@nogc extern(C) void __assert(const char* file, const char* expr, uint line);

// getopt keeps all of its state in globals; optind = 0 forces a full
// re-initialization on the next call (musl resets __optpos as well).
private void resetGetopt() @nogc nothrow
{
	optind = 0;
	optarg = null;
	optopt = 0;
	opterr = 0;
}

@nogc
extern (C) void test_getopt()
{
	// The table is terminated by an all-zero entry, as C requires.
	option[5] longopts = [
		option("long1", no_argument, null, 1000),
		option("long2", required_argument, null, 1001),
		option("long3", optional_argument, null, 1002),
		option("alpha", no_argument, null, 1003),
		option(null, 0, null, 0),
	];

	// Every argv below carries a null terminator past argc, as C
	// guarantees for main()'s argv: the missing-argument paths read it.

	// short option, then long option with a separate argument, then end
	{
		const(char)*[5] argv = ["prog".ptr, "-a".ptr, "--long2".ptr, "x".ptr, null];
		resetGetopt();
		int r1 = getopt_long(4, argv.ptr, cast(char*)"ab:", longopts.ptr, null);
		if (r1 != 'a' || optarg !is null)
			__assert(__FILE__.ptr, "getopt_long -a -> 'a', optarg null".ptr, __LINE__);
		int r2 = getopt_long(4, argv.ptr, cast(char*)"ab:", longopts.ptr, null);
		if (r2 != 1001 || optarg is null || strncmp(optarg, "x", 2) != 0)
			__assert(__FILE__.ptr, "getopt_long --long2 x -> 1001, optarg \"x\"".ptr, __LINE__);
		int r3 = getopt_long(4, argv.ptr, cast(char*)"ab:", longopts.ptr, null);
		if (r3 != -1 || optind != 4)
			__assert(__FILE__.ptr, "getopt_long end -> -1, optind 4".ptr, __LINE__);
	}

	// --name=value
	{
		const(char)*[3] argv = ["prog".ptr, "--long2=y".ptr, null];
		resetGetopt();
		int r1 = getopt_long(2, argv.ptr, cast(char*)"ab:", longopts.ptr, null);
		if (r1 != 1001 || optarg is null || strncmp(optarg, "y", 2) != 0)
			__assert(__FILE__.ptr, "getopt_long --long2=y -> 1001, optarg \"y\"".ptr, __LINE__);
		if (getopt_long(2, argv.ptr, cast(char*)"ab:", longopts.ptr, null) != -1)
			__assert(__FILE__.ptr, "getopt_long --long2=y end -> -1".ptr, __LINE__);
	}

	// -- terminator: processing stops and optind moves past it
	{
		const(char)*[5] argv = ["prog".ptr, "-a".ptr, "--".ptr, "-b".ptr, null];
		resetGetopt();
		if (getopt_long(4, argv.ptr, cast(char*)"ab", longopts.ptr, null) != 'a')
			__assert(__FILE__.ptr, "getopt_long before -- -> 'a'".ptr, __LINE__);
		int r2 = getopt_long(4, argv.ptr, cast(char*)"ab", longopts.ptr, null);
		if (r2 != -1 || optind != 3)
			__assert(__FILE__.ptr, "getopt_long \"--\" -> -1, optind 3".ptr, __LINE__);
	}

	// -abc clustering
	{
		const(char)*[3] argv = ["prog".ptr, "-ab".ptr, null];
		resetGetopt();
		int r1 = getopt_long(2, argv.ptr, cast(char*)"ab", longopts.ptr, null);
		int r2 = getopt_long(2, argv.ptr, cast(char*)"ab", longopts.ptr, null);
		int r3 = getopt_long(2, argv.ptr, cast(char*)"ab", longopts.ptr, null);
		if (r1 != 'a' || r2 != 'b' || r3 != -1)
			__assert(__FILE__.ptr, "getopt_long -ab -> 'a' 'b' -1".ptr, __LINE__);
	}

	// short option with an attached argument (-bx) and a separate one (-b x)
	{
		const(char)*[3] argv = ["prog".ptr, "-bx".ptr, null];
		resetGetopt();
		int r1 = getopt_long(2, argv.ptr, cast(char*)"ab:", longopts.ptr, null);
		if (r1 != 'b' || optarg is null || strncmp(optarg, "x", 2) != 0)
			__assert(__FILE__.ptr, "getopt_long -bx -> 'b', optarg \"x\"".ptr, __LINE__);
	}
	{
		const(char)*[4] argv = ["prog".ptr, "-b".ptr, "x".ptr, null];
		resetGetopt();
		int r1 = getopt(3, argv.ptr, cast(char*)"ab:");
		if (r1 != 'b' || optarg is null || strncmp(optarg, "x", 2) != 0 || optind != 3)
			__assert(__FILE__.ptr, "getopt -b x -> 'b', optarg \"x\", optind 3".ptr, __LINE__);
	}

	// unknown short option: '?' + optopt; opterr = 1 prints to stderr,
	// a leading ':' in optstring silences the message
	{
		const(char)*[3] argv = ["prog".ptr, "-z".ptr, null];
		resetGetopt();
		int r1 = getopt_long(2, argv.ptr, cast(char*)"a", longopts.ptr, null);
		if (r1 != '?' || optopt != 'z')
			__assert(__FILE__.ptr, "unknown -z, opterr=0 -> '?', optopt 'z'".ptr, __LINE__);
		resetGetopt();
		opterr = 1;
		int r2 = getopt_long(2, argv.ptr, cast(char*)"a", longopts.ptr, null);
		if (r2 != '?' || optopt != 'z')
			__assert(__FILE__.ptr, "unknown -z, opterr=1 -> '?', optopt 'z'".ptr, __LINE__);
		resetGetopt();
		opterr = 1;
		int r3 = getopt_long(2, argv.ptr, cast(char*)":a", longopts.ptr, null);
		if (r3 != '?' || optopt != 'z')
			__assert(__FILE__.ptr, "unknown -z, optstring \":a\" -> '?' silently".ptr, __LINE__);
	}

	// missing argument: '?' normally, ':' with a leading ':' optstring
	{
		const(char)*[3] argv = ["prog".ptr, "-a".ptr, null];
		resetGetopt();
		int r1 = getopt_long(2, argv.ptr, cast(char*)"a:", longopts.ptr, null);
		if (r1 != '?' || optopt != 'a')
			__assert(__FILE__.ptr, "missing arg -a -> '?', optopt 'a'".ptr, __LINE__);
		resetGetopt();
		if (getopt_long(2, argv.ptr, cast(char*)":a:", longopts.ptr, null) != ':')
			__assert(__FILE__.ptr, "missing arg -a, optstring \":a:\" -> ':'".ptr, __LINE__);
	}
	{
		const(char)*[3] argv = ["prog".ptr, "--long2".ptr, null];
		resetGetopt();
		int r1 = getopt_long(2, argv.ptr, cast(char*)"ab:", longopts.ptr, null);
		if (r1 != '?' || optopt != 1001)
			__assert(__FILE__.ptr, "missing arg --long2 -> '?', optopt 1001".ptr, __LINE__);
		resetGetopt();
		if (getopt_long(2, argv.ptr, cast(char*)":ab:", longopts.ptr, null) != ':')
			__assert(__FILE__.ptr, "missing arg --long2, leading ':' -> ':'".ptr, __LINE__);
		resetGetopt();
		opterr = 1;
		if (getopt_long(2, argv.ptr, cast(char*)"ab:", longopts.ptr, null) != '?')
			__assert(__FILE__.ptr, "missing arg --long2, opterr=1 -> '?'".ptr, __LINE__);
	}

	// unknown long option and ambiguous abbreviation (both print with
	// opterr = 1); an unambiguous abbreviation is accepted
	{
		const(char)*[3] argv = ["prog".ptr, "--nope".ptr, null];
		resetGetopt();
		opterr = 1;
		int r1 = getopt_long(2, argv.ptr, cast(char*)"ab:", longopts.ptr, null);
		if (r1 != '?' || optopt != 0)
			__assert(__FILE__.ptr, "unknown --nope -> '?', optopt 0".ptr, __LINE__);
	}
	{
		const(char)*[3] argv = ["prog".ptr, "--long".ptr, null];
		resetGetopt();
		opterr = 1;
		if (getopt_long(2, argv.ptr, cast(char*)"ab:", longopts.ptr, null) != '?')
			__assert(__FILE__.ptr, "ambiguous --long -> '?'".ptr, __LINE__);
	}
	{
		const(char)*[3] argv = ["prog".ptr, "--alph".ptr, null];
		resetGetopt();
		if (getopt_long(2, argv.ptr, cast(char*)"ab:", longopts.ptr, null) != 1003)
			__assert(__FILE__.ptr, "unambiguous --alph -> 1003".ptr, __LINE__);
	}

	// getopt_long_only: single-dash long options; a single character that
	// is a valid short option stays a short option
	{
		const(char)*[3] argv = ["prog".ptr, "-long1".ptr, null];
		resetGetopt();
		if (getopt_long_only(2, argv.ptr, cast(char*)"ab:", longopts.ptr, null) != 1000)
			__assert(__FILE__.ptr, "getopt_long_only -long1 -> 1000".ptr, __LINE__);
	}
	{
		const(char)*[3] argv = ["prog".ptr, "-a".ptr, null];
		resetGetopt();
		if (getopt_long_only(2, argv.ptr, cast(char*)"ab:", longopts.ptr, null) != 'a')
			__assert(__FILE__.ptr, "getopt_long_only -a -> short 'a'".ptr, __LINE__);
	}
	{
		const(char)*[3] argv = ["prog".ptr, "-long2=z".ptr, null];
		resetGetopt();
		int r1 = getopt_long_only(2, argv.ptr, cast(char*)"ab:", longopts.ptr, null);
		if (r1 != 1001 || optarg is null || strncmp(optarg, "z", 2) != 0)
			__assert(__FILE__.ptr, "getopt_long_only -long2=z -> 1001, optarg \"z\"".ptr, __LINE__);
	}

	// flag/val entries: *flag = val and 0 is returned; idx gets the index
	{
		int flagvar = 0;
		option[3] flagtable = [
			option("setflag", no_argument, &flagvar, 42),
			option("other", no_argument, null, 7),
			option(null, 0, null, 0),
		];
		const(char)*[3] argv = ["prog".ptr, "--setflag".ptr, null];
		resetGetopt();
		int idx = -1;
		int r1 = getopt_long(2, argv.ptr, cast(char*)"ab:", flagtable.ptr, &idx);
		if (r1 != 0 || flagvar != 42 || idx != 0)
			__assert(__FILE__.ptr, "flag entry -> 0, *flag = val, idx = 0".ptr, __LINE__);
	}

	// optional_argument: value only when attached with '='
	{
		const(char)*[4] argv = ["prog".ptr, "--long3".ptr, "v".ptr, null];
		resetGetopt();
		int r1 = getopt_long(3, argv.ptr, cast(char*)"ab:", longopts.ptr, null);
		if (r1 != 1002 || optarg !is null)
			__assert(__FILE__.ptr, "getopt_long --long3 -> 1002, optarg null".ptr, __LINE__);
		int r2 = getopt_long(3, argv.ptr, cast(char*)"ab:", longopts.ptr, null);
		if (r2 != -1 || optind != 2)
			__assert(__FILE__.ptr, "getopt_long --long3 leaves the next argument".ptr, __LINE__);
	}
	{
		const(char)*[3] argv = ["prog".ptr, "--long3=v".ptr, null];
		resetGetopt();
		int r1 = getopt_long(2, argv.ptr, cast(char*)"ab:", longopts.ptr, null);
		if (r1 != 1002 || optarg is null || strncmp(optarg, "v", 2) != 0)
			__assert(__FILE__.ptr, "getopt_long --long3=v -> 1002, optarg \"v\"".ptr, __LINE__);
	}

	// plain getopt(): stops at the first non-option argument
	{
		const(char)*[4] argv = ["prog".ptr, "-a".ptr, "file".ptr, null];
		resetGetopt();
		if (getopt(3, argv.ptr, cast(char*)"a") != 'a')
			__assert(__FILE__.ptr, "getopt -a -> 'a'".ptr, __LINE__);
		int r2 = getopt(3, argv.ptr, cast(char*)"a");
		if (r2 != -1 || optind != 2)
			__assert(__FILE__.ptr, "getopt stops at the first non-option".ptr, __LINE__);
	}
	// ... unless optstring starts with '-', which returns non-options as 1
	{
		const(char)*[3] argv = ["prog".ptr, "file".ptr, null];
		resetGetopt();
		int r1 = getopt(2, argv.ptr, cast(char*)"-a");
		if (r1 != 1 || optarg is null || strncmp(optarg, "file", 5) != 0)
			__assert(__FILE__.ptr, "getopt optstring \"-a\" -> 1, optarg \"file\"".ptr, __LINE__);
	}
	// a lone "-" is not an option and is not consumed
	{
		const(char)*[3] argv = ["prog".ptr, "-".ptr, null];
		resetGetopt();
		int r1 = getopt(2, argv.ptr, cast(char*)"a");
		if (r1 != -1 || optind != 1)
			__assert(__FILE__.ptr, "getopt lone \"-\" -> -1, optind 1".ptr, __LINE__);
	}

	printf("getopt ok (short/long/long_only, clustering, --, errors, flags)\n");
}
