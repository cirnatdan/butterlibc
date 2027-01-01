module stdlib.strtol;

import config : c_long;
import errno : errno, ERANGE;
import limits : LONG_MAX, LONG_MIN;
import stdint : intmax_t;

extern(C) @nogc nothrow intmax_t strtoimax(scope const char* nptr, char** endptr, int base);

extern(C):
@nogc:
nothrow:

///
c_long strtol(scope const char* nptr, char** endptr, int base)
{
	intmax_t v = strtoimax(nptr, endptr, base);
	if (v > cast(intmax_t)LONG_MAX)
	{
		errno = ERANGE;
		return cast(c_long)LONG_MAX;
	}
	if (v < cast(intmax_t)LONG_MIN)
	{
		errno = ERANGE;
		return cast(c_long)LONG_MIN;
	}
	return cast(c_long)v;
}
