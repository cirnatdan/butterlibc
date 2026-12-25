// No module declaration: this file imports stdlib (for malloc), which
// imports the root string.d module, and module `string` cannot coexist
// with package `string` in one compilation. Like string/memcpy.d and
// string/strchrnul.d, the module name is inferred from the file name;
// the Makefile compiles this file in its own invocation (same pattern
// as stdlib/package.d) so the package string modules are not loaded.
import stdlib : malloc;
import string : strlen, memcpy;

extern(C):
@nogc:
nothrow:

///
char* strdup(scope const char* s)
{
	if (s is null) return null;
	size_t len = strlen(s) + 1;
	char* p = cast(char*)malloc(len);
	if (p is null) return null;
	memcpy(p, s, len);
	return p;
}
