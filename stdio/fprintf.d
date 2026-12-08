module stdio.fprintf;

import stdio;
import stdarg;

version (Linux_Musl)
{
    extern (C):

    /// fprintf for Linux_Musl - write formatted output to stream
    /// (vfprintf itself lives in stdio/vfprintf.d)
    int fprintf(FILE* stream, scope const char* format, ...)
    {
        va_list va;
        va_start(va, format);
        const int ret = vfprintf(stream, format, va);
        va_end(va);
        return ret;
    }
}
// (fprintf/vfprintf are aliased to __mingw_* under MinGW)
else version (MinGW)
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
