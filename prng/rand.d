__gshared static ulong seed;

@nogc
extern(C) void srand(uint s)
{
	seed = s-1;
}

@nogc
extern(C) int rand()
{
	seed = 6364136223846793005UL*seed + 1;
	return seed>>33;
}

@nogc
extern(C) void srand48(uint s)
{
	seed = (cast(ulong)s << 16) | 0x330E;
}

@nogc
extern(C) long lrand48()
{
	seed = 6364136223846793005UL*seed + 1;
	return cast(long)(seed>>17) & 0x7FFFFFFF;
}

unittest
{
	srand(10);
	
	int random = rand();

	int expected = 225495755;
	//assert(expected == random);
}