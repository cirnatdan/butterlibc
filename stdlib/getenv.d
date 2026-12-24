module stdlib.getenv;

// Signatures live in the package module; import them instead of redefining
// them here (qsort.d pattern).
import string : strlen, strncmp;

extern (C):

// Defined in tls.d; __init_tls points it at envp on the initial stack.
extern __gshared char** environ;

@nogc:
nothrow:

///
char* getenv(scope const char* name)
{
	if (name is null || environ is null)
		return null;
	immutable nameLen = strlen(name);
	// A name containing '=' is not a variable name: reject it so that
	// getenv("TOKEN=a") cannot match the value part of "TOKEN=a=b".
	for (size_t i = 0; i < nameLen; i++)
		if (name[i] == '=')
			return null;
	for (char** e = environ; *e !is null; e++)
	{
		const char* entry = *e;
		// match the "name=" prefix exactly: "PATH" must not match "PATHX=..."
		if (strncmp(entry, name, nameLen) == 0 && entry[nameLen] == '=')
			return cast(char*)entry + nameLen + 1;
	}
	return null;
}
