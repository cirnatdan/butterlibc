module stdlib.wctomb;

// wctomb() is a <stdlib.h> function: declared in stdlib/package.d, implemented
// here (upstream keeps wctomb in core/stdc/stdlib.d and out of core/stdc/wchar_.d).
// wcrtomb()/mbstate_t come from wchar_.

import stddef : wchar_t;
import wchar_ : mbstate_t, wcrtomb;

extern (C):

int wctomb(char* s, wchar_t wc)
{
    if (!s) return 0;
    return cast(int)wcrtomb(s, wc, cast(mbstate_t*)(0));
}
