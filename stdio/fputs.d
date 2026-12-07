module stdio.fputs;

import stdio;

version (Linux_Musl)
{
    extern (C):

    /// fputs for Linux_Musl - write a string to stream
    int fputs(scope const char* s, FILE* stream)
    {
        if (!s) return EOF;
        if (stream is null || stream.write is null || (stream.flags & F_NOWR)) {
            if (stream !is null) {
                auto pflags = cast(uint*)&stream.flags;
                *pflags = *pflags | F_ERR;
            }
            return EOF;
        }
        // byte-output establishes byte orientation (C99)
        if (stream.mode == 0)
            stream.mode = -1;
        size_t len = 0;
        while (s[len]) len++;
        if (len > 0 && stream.write(stream, cast(const(ubyte*))s, len) != len) {
            auto pflags = cast(uint*)&stream.flags;
            *pflags = *pflags | F_ERR;
            return EOF;
        }
        return 0;
    }
}
else
{
    extern (C):

    ///
    int fputs(scope const char* s, FILE* stream)
    {
        //stub
        return 0;
    }
}
