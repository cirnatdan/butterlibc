module string.strncpy;

extern(C):
@nogc:
nothrow:

///
char* strncpy(return char* s1, scope const char* s2, size_t n) pure
{
    size_t i = 0;
    for (; i < n && s2[i] != '\0'; i++)
        s1[i] = s2[i];
    for (; i < n; i++)
        s1[i] = '\0';
    return s1;
}
