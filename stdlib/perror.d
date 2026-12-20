module stdlib.perror;

// perror() depends on fprintf, which is only implemented for Linux_Musl
// (the else branch of stdio/fprintf.d is a silent stub). Reject other
// configurations loudly instead of building a perror that prints nothing.
version (Linux_Musl)
{
    import stdio : stderr;
    import stdio.fprintf : fprintf;
    import string : strerror;
    import errno : errno;

    extern(C):

    // perror(): print "<s>: <strerror(errno)>\n" to stderr; a null or empty s
    // prints just the error message. errno is saved and restored so the call
    // does not modify it (matches musl perror.c).
    void perror(const char* s)
    {
        const int e = errno;
        if (s !is null && *s != '\0')
            fprintf(stderr, "%s: %s\n", s, strerror(e));
        else
            fprintf(stderr, "%s\n", strerror(e));
        errno = e;
    }
}
else
{
    static assert(false, "stdlib.perror: perror() is only implemented for Linux_Musl");
}
