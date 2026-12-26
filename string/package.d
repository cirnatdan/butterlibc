/**
 * D header file for C99.
 *
 * $(C_HEADER_DESCRIPTION pubs.opengroup.org/onlinepubs/009695399/basedefs/_string.h.html, _string.h)
 *
 * Copyright: Copyright Sean Kelly 2005 - 2009.
 * License: Distributed under the
 *      $(LINK2 http://www.boost.org/LICENSE_1_0.txt, Boost Software License 1.0).
 *    (See accompanying file LICENSE)
 * Authors:   Sean Kelly
 * Source:    $(DRUNTIMESRC core/stdc/_string.d)
 * Standards: ISO/IEC 9899:1999 (E)
 */
module string;

version (OSX)
    version = Darwin;
else version (iOS)
    version = Darwin;
else version (TVOS)
    version = Darwin;
else version (WatchOS)
    version = Darwin;

// Those libs don't expose the mandated C interface
version (CRuntime_Glibc)
    version = ReturnStrerrorR;
else version (CRuntime_UClibc)
    version = ReturnStrerrorR;

extern (C):
@system:
nothrow:
@nogc:

///
void* memchr(return const void* s, int c, size_t n) pure
{
    const(ubyte)* p = cast(const(ubyte)*) s;
    for (size_t i = 0; i < n; i++)
        if (p[i] == cast(ubyte) c)
            return cast(void*) (p + i);
    return null;
}
///
int   memcmp(scope const void* s1, scope const void* s2, size_t n) pure;
///
void* memcpy(return void* s1, scope const void* s2, size_t n) pure;
version (Windows)
{
    ///
    int memicmp(scope const char* s1, scope const char* s2, size_t n);
}
///
void* memmove(return void* s1, scope const void* s2, size_t n) pure;
/**
 * https://github.com/DevSolar/pdclib/blob/cadb3570d551369f98610ae5a31946edeec63973/functions/string/memset.c
 */
void* memset(return void* s, int c, size_t n) pure
{
    ubyte* p = cast(ubyte*) s;
    while ( n-- )
    {
        *p++ = cast(ubyte) c;
    }
    return s;
}

///
char*  strcat(return char* s1, scope const char* s2) pure;
///
inout(char)*  strchr(return inout(char)* s, int c) pure;
///
int    strcmp(scope const char* s1, scope const char* s2) pure
{
    const(char)* p1 = s1;
    const(char)* p2 = s2;
    while (*p1 != '\0' && *p1 == *p2)
    {
        p1++;
        p2++;
    }
    return cast(int)(cast(ubyte)*p1 - cast(ubyte)*p2);
}
///
int    strcoll(scope const char* s1, scope const char* s2);
///
char*  strcpy(return char* s1, scope const char* s2) pure;
///
size_t strcspn(scope const char* s1, scope const char* s2) pure;
///
char*  strdup(scope const char *s);
///
char*  strerror(int errnum);
// This `strerror_r` definition is not following the POSIX standard
version (ReturnStrerrorR)
{
    ///
    const(char)* strerror_r(int errnum, return char* buf, size_t buflen);
}
// This one is
else
{
    int strerror_r(int errnum, scope char* buf, size_t buflen);
}
///
size_t strlen(scope const char* s) pure;
///
char*  strncat(return char* s1, scope const char* s2, size_t n) pure;
///
int    strncmp(scope const char* s1, scope const char* s2, size_t n) pure;
///
char*  strncpy(return char* s1, scope const char* s2, size_t n) pure;
///
inout(char)*  strpbrk(return inout(char)* s1, scope const char* s2) pure;
///
inout(char)*  strrchr(return inout(char)* s, int c) pure;
///
size_t strspn(scope const char* s1, scope const char* s2) pure
{
    size_t n = 0;
    while (s1[n] != '\0')
    {
        bool found = false;
        for (size_t i = 0; s2[i] != '\0'; i++)
            if (s2[i] == s1[n])
            {
                found = true;
                break;
            }
        if (!found)
            break;
        n++;
    }
    return n;
}
///
inout(char)*  strstr(return inout(char)* s1, scope const char* s2) pure;
///
char*  strtok(return char* s1, scope const char* s2);
///
size_t strxfrm(scope char* s1, scope const char* s2, size_t n);