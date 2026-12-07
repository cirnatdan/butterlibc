module stdio.fprintf;

import stdio;
import stdarg;

// (fprintf/vfprintf are aliased to __mingw_* under MinGW)
version (MinGW)
{
}
else
{
    extern (C):

    ///
    int fprintf(FILE* stream, scope const char* format, ...)
    {
        //stub
        return 0;
    }
}
