DMD ?= ldmd2
VERSION ?= Linux_Musl
OS = linux
ARCH ?= X86_64

# Installation settings
PREFIX ?= /usr/local
LIBDIR ?= $(PREFIX)/lib
DESTDIR ?=

# Cross-compiler tools (automatically set for AArch64)
.if ${ARCH} == aarch64
AS := aarch64-linux-gnu-as
CC := aarch64-linux-gnu-gcc
LD := aarch64-linux-gnu-ld
.else
AS ?= as
CC ?= gcc
LD ?= ld
.endif

# Cross-compile for the target OS/libc regardless of the host: a host-targeting
# LDC predefines the host's versions (e.g. CRuntime_Glibc on glibc), which would
# shadow the -version=$(VERSION) blocks in the sources. Overriding the LLVM
# target triple drops those predefined versions, so -version=$(VERSION) alone
# decides. One entry per (VERSION, ARCH). LDC only: DMD has no -mtriple switch.
# Kept in a separate variable so a command-line DMD_FLAGS=... override does not
# drop it. Compare the DMD basename so DMD=/usr/bin/dmd is detected.
.if ${DMD:T} != "dmd"
.if ${VERSION} == Linux_Musl
.if ${ARCH} == X86_64
TARGET_TRIPLE = -mtriple=x86_64-linux-musl
.elif ${ARCH} == aarch64
TARGET_TRIPLE = -mtriple=aarch64-linux-musl
.endif
.endif
.endif

# Set DMD flags based on architecture
.if ${ARCH} == aarch64
DMD_FLAGS = -mtriple=aarch64-linux-gnu
.elif ${ARCH} == X86_64
.if ${TARGET_TRIPLE:U}
DMD_FLAGS ?= # a target triple conflicts with -m64
.else
DMD_FLAGS ?= -m64
.endif
.endif

# Compiler-specific flags
.if ${DMD} == "dmd"
# DMD compiler - avoid standard library imports with -betterC and disable bounds checking
DMD_FLAGS += -noboundscheck
.else
# LDC compiler (default)
# DMD_FLAGS is set above based on ARCH
.endif

default: crt0.o
	$(DMD) -fPIC -betterC -c -defaultlib= -conf= -version=$(VERSION) *.d -op -debug $(DMD_FLAGS) $(TARGET_TRIPLE)
	$(DMD) -fPIC -betterC -c -version=$(VERSION) exit/*.d -unittest -op -debug $(DMD_FLAGS) $(TARGET_TRIPLE)
	$(DMD) -fPIC -betterC -c -defaultlib= -conf= -version=$(VERSION) posix/*.d -unittest -op -debug $(DMD_FLAGS) $(TARGET_TRIPLE)
	$(DMD) -fPIC -betterC -c -defaultlib= -conf= -version=$(VERSION) posix/sys/*.d -unittest -op -debug $(DMD_FLAGS) $(TARGET_TRIPLE)
	rm -f stdlib.o
	rm -f stdlib/perror.o # stale object from before perror.d moved to stdio/
	$(DMD) -fPIC -betterC -c -version=$(VERSION) stdlib/package.d -op -debug $(DMD_FLAGS) $(TARGET_TRIPLE)
	$(DMD) -fPIC -betterC -c -version=$(VERSION) $$(ls stdlib/*.d | grep -v 'stdlib/package\.d') -unittest -op -debug $(DMD_FLAGS) $(TARGET_TRIPLE)
	$(DMD) -fPIC -betterC -c -version=$(VERSION) prng/rand.d -unittest -op -debug $(DMD_FLAGS) $(TARGET_TRIPLE)
	$(DMD) -fPIC -betterC -c -defaultlib= -conf= -version=$(VERSION) stdio/*.d -op -debug $(DMD_FLAGS) $(TARGET_TRIPLE)
	$(DMD) -fPIC -betterC -c -defaultlib= -conf= -version=$(VERSION) sys/linux/*.d -op -debug $(DMD_FLAGS) $(TARGET_TRIPLE)
	rm -f string.o # stale object from before string.d moved to string/package.d
	$(DMD) -fPIC -betterC -c -version=$(VERSION) string/*.d -op -debug $(DMD_FLAGS) $(TARGET_TRIPLE)

crt0.o: crt/$(OS)/$(ARCH)/crt0.s
	${AS} -o crt0.o crt/$(OS)/$(ARCH)/crt0.s

libbutterc.so: default crt0.o
	${LD} -o libbutterc.so \
	    *.o \
	    exit/*.o \
	    posix/*.o posix/sys/*.o \
	    prng/*.o \
	    stdio/*.o \
	    stdlib/*.o \
	    string/*.o \
	    sys/linux/*.o \
	    -shared

# The test link list is curated: globbing would pull in objects that
# collide with test shims (e.g. posix/unistd.o lseek vs the wrapper in
# tests/test_stdio.d). One object per line, libbutterc.so style, so
# parallel PRs adding objects at different anchors merge cleanly.
test: default crt0.o
	rm -f tests/*.o
	$(DMD) -betterC -c -version=$(VERSION) tests/*.d -op -debug $(DMD_FLAGS) $(TARGET_TRIPLE)
	$(LD) -o tests.exe -static \
	    crt0.o \
	    tls.o \
	    stdio/printf.o \
	    stdio/fopen.o \
	    stdio/fclose.o \
	    stdio/fread.o \
	    stdio/fgets.o \
	    stdio/ferror.o \
	    stdio/feof.o \
	    stdio/fflush.o \
	    stdio/fseek.o \
	    stdio/ftell.o \
	    stdio/rewind.o \
	    stdio/putc.o \
	    stdio/fputs.o \
	    stdio/__fopen_read.o \
	    stdio/__stdio_read.o \
	    stdio/__stdio_write.o \
	    stdio/__stdio_seek.o \
	    stdio/__stdio_close.o \
	    stdio/__towrite.o \
	    stdio/stdin.o \
	    stdio/stdout.o \
	    stdio/stderr.o \
	    stdio/__stdout_write.o \
	    stdio/fwrite.o \
	    string/package.o \
	    prng/rand.o \
	    stdarg.o \
	    exit/assert.o \
	    exit/exit.o \
	    string/memcpy.o \
	    string/strcpy.o \
	    string/strlen.o \
	    string/strncmp.o \
	    string/strcat.o \
	    string/strrchr.o \
	    string/strstr.o \
	    string/strdup.o \
	    object.o \
	    errno.o \
	    stdlib/atoi.o \
	    stdlib/strtoimax.o \
	    stdlib/malloc.o \
	    stdlib/abort.o \
	    stdio/perror.o \
	    stdlib/qsort.o \
	    stdlib/wctomb.o \
	    stdlib/getenv.o \
	    stdlib/getopt.o \
	    wchar_.o \
	    stdio/fgetwc.o \
	    stdio/fputwc.o \
	    stdio/__fgetwc_unlocked.o \
	    stdio/putc_unlocked.o \
	    stdio/getc_unlocked.o \
	    stdio/fputc.o \
	    stdio/fwide.o \
	    stdio/ungetc.o \
	    stdio/__toread.o \
	    stdio/__uflow.o \
	    stdio/__overflow.o \
	    posix/locale.o \
	    ctype.o \
	    string/strerror.o \
	    stdio/fprintf.o \
	    stdio/vfprintf.o \
	    posix/sys/writev.o \
	    posix/sys/read.o \
	    posix/sys/open.o \
	    posix/sys/uio.o \
	    posix/sys/ioctl.o \
	    sys/linux/syscalls.o \
	    tests/*.o #-macosx_version_min 10.7.0
	BUTTERLIBC_TEST_ENV=set ./tests.exe

.PHONY: all test clean install uninstall

all: libbutterc.so

clean:
	rm tests.exe || true
	rm *.o */*.o */*/*.o || true
	rm *.dylib || true
	rm libbutterc.so || true

install: libbutterc.so
	install -d "$(DESTDIR)$(LIBDIR)"
	install -m 644 libbutterc.so "$(DESTDIR)$(LIBDIR)/"
	@echo "Installed libbutterc.so to $(DESTDIR)$(LIBDIR)/"
	@echo "Note: System-wide installation to /usr/local may require sudo"

uninstall:
	rm -f "$(DESTDIR)$(LIBDIR)/libbutterc.so"
	@echo "Uninstalled libbutterc.so from $(DESTDIR)$(LIBDIR)/"
