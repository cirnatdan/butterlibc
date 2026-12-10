module stdlib.atoi;

extern(C):
@nogc:
nothrow:

///
int atoi(scope const char* nptr)
{
    return cast(int)atol(nptr);
}

///
long atol(scope const char* nptr)
{
    long v = 0;
    int sign = 1;
    const(char)* p = nptr;
    // skip whitespace
    while (*p == ' ' || *p == '\t' || *p == '\n' ||
           *p == '\r' || *p == '\f' || *p == '\v')
        p++;
    if (*p == '-') { sign = -1; p++; }
    else if (*p == '+') { p++; }
    while (*p >= '0' && *p <= '9')
    {
        v = v * 10 + (*p - '0');
        p++;
    }
    return sign * v;
}
