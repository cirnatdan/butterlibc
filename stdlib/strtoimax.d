import errno : errno, ERANGE, EINVAL;
import stdint : intmax_t, uintmax_t, INTMAX_MAX, INTMAX_MIN, UINTMAX_MAX;

private int digitValue(char c) @nogc nothrow
{
	if (c >= '0' && c <= '9') return c - '0';
	if (c >= 'a' && c <= 'z') return c - 'a' + 10;
	if (c >= 'A' && c <= 'Z') return c - 'A' + 10;
	return -1;
}

// Shared parser for strtoimax/strtoumax: skips whitespace and an optional sign,
// auto-detects the base for base==0, and accumulates the magnitude. Sets *endptr
// (to nptr when no digits were consumed) plus the any/neg/overflow flags.
private uintmax_t parseUmax(scope const char* nptr, char** endptr, int base,
                           out bool any, out bool neg, out bool overflow) @nogc nothrow
{
	const(char)* p = nptr;
	while (*p == ' ' || *p == '\t' || *p == '\n' ||
	       *p == '\r' || *p == '\f' || *p == '\v')
		p++;
	neg = false;
	if (*p == '-') { neg = true; p++; }
	else if (*p == '+') { p++; }

	if (base == 0)
	{
		if (p[0] == '0' && (p[1] == 'x' || p[1] == 'X') &&
		    digitValue(p[2]) >= 0 && digitValue(p[2]) < 16)
		{
			base = 16;
			p += 2;
		}
		else if (p[0] == '0')
			base = 8;
		else
			base = 10;
	}
	else if (base == 16 && p[0] == '0' && (p[1] == 'x' || p[1] == 'X') &&
	         digitValue(p[2]) >= 0 && digitValue(p[2]) < 16)
		p += 2;

	const(char)* digits = p;
	uintmax_t v = 0;
	overflow = false;
	for (int d = digitValue(*p); d >= 0 && d < base; d = digitValue(*p))
	{
		if (v > (UINTMAX_MAX - cast(uintmax_t)d) / cast(uintmax_t)base)
			overflow = true;
		else
			v = v * cast(uintmax_t)base + cast(uintmax_t)d;
		p++;
	}
	any = p > digits;
	if (endptr !is null)
		*endptr = cast(char*)(any ? p : nptr);
	return v;
}

extern(C):
@nogc:
nothrow:

///
intmax_t strtoimax(scope const char* nptr, char** endptr, int base)
{
	if (base < 0 || base == 1 || base > 36)
	{
		errno = EINVAL;
		if (endptr !is null) *endptr = cast(char*)nptr;
		return 0;
	}
	bool any, neg, overflow;
	uintmax_t v = parseUmax(nptr, endptr, base, any, neg, overflow);
	if (!any)
		return 0;
	if (overflow)
	{
		errno = ERANGE;
		return neg ? INTMAX_MIN : INTMAX_MAX;
	}
	if (neg)
	{
		if (v > cast(uintmax_t)INTMAX_MAX + 1)
		{
			errno = ERANGE;
			return INTMAX_MIN;
		}
		return cast(intmax_t)(-v);
	}
	if (v > cast(uintmax_t)INTMAX_MAX)
	{
		errno = ERANGE;
		return INTMAX_MAX;
	}
	return cast(intmax_t)v;
}

///
uintmax_t strtoumax(scope const char* nptr, char** endptr, int base)
{
	if (base < 0 || base == 1 || base > 36)
	{
		errno = EINVAL;
		if (endptr !is null) *endptr = cast(char*)nptr;
		return 0;
	}
	bool any, neg, overflow;
	uintmax_t v = parseUmax(nptr, endptr, base, any, neg, overflow);
	if (!any)
		return 0;
	if (overflow)
	{
		errno = ERANGE;
		return UINTMAX_MAX;
	}
	return neg ? -v : v;
}
