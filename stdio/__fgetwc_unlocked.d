module stdio.__fgetwc_unlocked;

import stdio;
import posix.locale : locale_t, CURRENT_LOCALE;
import wchar_;

extern(C):
nothrow:
@nogc:

private wint_t __fgetwc_unlocked_internal(FILE *f)
{
	wchar_t wc;
	int c;
	size_t l;

	mbstate_t st = cast(mbstate_t)0;
	ubyte b;
	int first = 1;
	do {
		c = getc_unlocked(f);
		b = cast(ubyte)c;
		if (c < 0) {
			return WEOF;
		}
		l = mbrtowc(&wc, cast(const char *)&b, 1, &st);
		if (l == -1) {
			if (!first) ungetc(b, f);
			return WEOF;
		}
		first = 0;
	} while (l == -2);

	return wc;
}

wint_t __fgetwc_unlocked(FILE *f)
{
	shared(locale_t*) ploc = &CURRENT_LOCALE;
	shared(locale_t) loc = *ploc;
	if (f.mode <= 0) fwide(f, 1);
	*ploc = f.locale;
	wchar_t wc = __fgetwc_unlocked_internal(f);
	*ploc = loc;
	return wc;
}
