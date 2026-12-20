module string.strerror;

import errno;

extern(C):
@nogc:
nothrow:

// strerror for Linux_Musl: static table for the common Linux errnos
// (messages match musl's strerror.c), with an "Unknown error N" fallback.
// The fallback writes into a static buffer, so - like the rest of
// butterlibc - this is not thread-safe.
char* strerror(int errnum)
{
	switch (errnum)
	{
	case EPERM:             return cast(char*)"Operation not permitted";
	case ENOENT:            return cast(char*)"No such file or directory";
	case ESRCH:             return cast(char*)"No such process";
	case EINTR:             return cast(char*)"Interrupted system call";
	case EIO:               return cast(char*)"I/O error";
	case ENXIO:             return cast(char*)"No such device or address";
	case E2BIG:             return cast(char*)"Argument list too long";
	case ENOEXEC:           return cast(char*)"Exec format error";
	case EBADF:             return cast(char*)"Bad file descriptor";
	case ECHILD:            return cast(char*)"No child processes";
	case EAGAIN:            return cast(char*)"Resource temporarily unavailable";
	case ENOMEM:            return cast(char*)"Out of memory";
	case EACCES:            return cast(char*)"Permission denied";
	case EFAULT:            return cast(char*)"Bad address";
	case ENOTBLK:           return cast(char*)"Block device required";
	case EBUSY:             return cast(char*)"Device or resource busy";
	case EEXIST:            return cast(char*)"File exists";
	case EXDEV:             return cast(char*)"Cross-device link";
	case ENODEV:            return cast(char*)"No such device";
	case ENOTDIR:           return cast(char*)"Not a directory";
	case EISDIR:            return cast(char*)"Is a directory";
	case EINVAL:            return cast(char*)"Invalid argument";
	case ENFILE:            return cast(char*)"File table overflow";
	case EMFILE:            return cast(char*)"Too many open files";
	case ENOTTY:            return cast(char*)"Inappropriate ioctl for device";
	case ETXTBSY:           return cast(char*)"Text file busy";
	case EFBIG:             return cast(char*)"File too large";
	case ENOSPC:            return cast(char*)"No space left on device";
	case ESPIPE:            return cast(char*)"Illegal seek";
	case EROFS:             return cast(char*)"Read-only file system";
	case EMLINK:            return cast(char*)"Too many links";
	case EPIPE:             return cast(char*)"Broken pipe";
	case EDOM:              return cast(char*)"Numerical argument out of domain";
	case ERANGE:            return cast(char*)"Numerical result out of range";
	case EDEADLK:           return cast(char*)"Resource deadlock avoided";
	case ENAMETOOLONG:      return cast(char*)"File name too long";
	case ENOLCK:            return cast(char*)"No locks available";
	case ENOSYS:            return cast(char*)"Function not implemented";
	case ENOTEMPTY:         return cast(char*)"Directory not empty";
	case ELOOP:             return cast(char*)"Too many levels of symbolic links";
	case ENOMSG:            return cast(char*)"No message of desired type";
	case EIDRM:             return cast(char*)"Identifier removed";
	case EOVERFLOW:         return cast(char*)"Value too large for defined data type";
	case EILSEQ:            return cast(char*)"Invalid or incomplete multibyte or wide character";
	case ENOTSOCK:          return cast(char*)"Socket operation on non-socket";
	case EDESTADDRREQ:      return cast(char*)"Destination address required";
	case EMSGSIZE:          return cast(char*)"Message too long";
	case EPROTOTYPE:        return cast(char*)"Protocol wrong type for socket";
	case ENOPROTOOPT:       return cast(char*)"Protocol not available";
	case EPROTONOSUPPORT:   return cast(char*)"Protocol not supported";
	case EOPNOTSUPP:        return cast(char*)"Operation not supported";
	case EAFNOSUPPORT:      return cast(char*)"Address family not supported by protocol";
	case EADDRINUSE:        return cast(char*)"Address already in use";
	case EADDRNOTAVAIL:     return cast(char*)"Cannot assign requested address";
	case ENETDOWN:          return cast(char*)"Network is down";
	case ENETUNREACH:       return cast(char*)"Network is unreachable";
	case ECONNABORTED:      return cast(char*)"Software caused connection abort";
	case ECONNRESET:        return cast(char*)"Connection reset by peer";
	case ENOBUFS:           return cast(char*)"No buffer space available";
	case EISCONN:           return cast(char*)"Transport endpoint is already connected";
	case ENOTCONN:          return cast(char*)"Transport endpoint is not connected";
	case ETIMEDOUT:         return cast(char*)"Connection timed out";
	case ECONNREFUSED:      return cast(char*)"Connection refused";
	case EHOSTUNREACH:      return cast(char*)"No route to host";
	case EALREADY:          return cast(char*)"Operation already in progress";
	case EINPROGRESS:       return cast(char*)"Operation now in progress";
	default:                break;
	}
	return unknown_error(errnum);
}

private __gshared char[32] unknown_buf;

// Formats "Unknown error %d" into unknown_buf, building from the end.
private char* unknown_error(int errnum)
{
	char* p = unknown_buf.ptr + unknown_buf.length;
	*--p = '\0';
	uint v = errnum < 0 ? cast(uint)(-(errnum + 1)) + 1u : cast(uint)errnum;
	do {
		*--p = cast(char)('0' + v % 10);
		v /= 10;
	} while (v);
	if (errnum < 0)
		*--p = '-';
	const char* prefix = "Unknown error ";
	const size_t plen = 14;
	char* q = p - plen;
	for (size_t i = 0; i < plen; i++)
		q[i] = prefix[i];
	return q;
}
