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

# Set DMD flags based on architecture
.if ${ARCH} == aarch64
DMD_FLAGS = -mtriple=aarch64-linux-gnu
.elif ${ARCH} == X86_64
.if ${VERSION} == Linux_Musl && ${DMD:T} != "dmd"
DMD_FLAGS ?= # musl triple goes in MUSL_TRIPLE below; -m64 conflicts with -mtriple
.else
DMD_FLAGS ?= -m64
.endif
.endif

# Cross-compile for musl regardless of the host C library: a glibc-targeting
# LDC predefines CRuntime_Glibc, which would shadow the version (Linux_Musl)
# blocks in the sources. Overriding the LLVM target triple drops that
# predefined version, so the Makefile's -version=$(VERSION) decides alone.
# LDC only: DMD has no -mtriple switch, so DMD builds keep the host triple.
# Kept in a separate variable so a command-line DMD_FLAGS=... override does
# not drop the triple. Compare the basename so DMD=/usr/bin/dmd is detected.
.if ${VERSION} == Linux_Musl && ${DMD:T} != "dmd"
.if ${ARCH} == X86_64
MUSL_TRIPLE = -mtriple=x86_64-linux-musl
.elif ${ARCH} == aarch64
MUSL_TRIPLE = -mtriple=aarch64-linux-musl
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
	$(DMD) -fPIC -betterC -c -defaultlib= -conf= -version=$(VERSION) *.d -op -debug $(DMD_FLAGS) $(MUSL_TRIPLE)
	$(DMD) -fPIC -betterC -c -version=$(VERSION) exit/*.d -unittest -op -debug $(DMD_FLAGS) $(MUSL_TRIPLE)
	$(DMD) -fPIC -betterC -c -defaultlib= -conf= -version=$(VERSION) posix/*.d -unittest -op -debug $(DMD_FLAGS) $(MUSL_TRIPLE)
	$(DMD) -fPIC -betterC -c -defaultlib= -conf= -version=$(VERSION) posix/sys/*.d -unittest -op -debug $(DMD_FLAGS) $(MUSL_TRIPLE)
	$(DMD) -fPIC -betterC -c -version=$(VERSION) stdlib/abs.d -unittest -op -debug $(DMD_FLAGS) $(MUSL_TRIPLE)
	$(DMD) -fPIC -betterC -c -version=$(VERSION) prng/rand.d -unittest -op -debug $(DMD_FLAGS) $(MUSL_TRIPLE)
	$(DMD) -fPIC -betterC -c -defaultlib= -conf= -version=$(VERSION) stdio/*.d -op -debug $(DMD_FLAGS) $(MUSL_TRIPLE)
	$(DMD) -fPIC -betterC -c -defaultlib= -conf= -version=$(VERSION) sys/linux/*.d -op -debug $(DMD_FLAGS) $(MUSL_TRIPLE)
	$(DMD) -fPIC -betterC -c -version=$(VERSION) string/*.d -op -debug $(DMD_FLAGS) $(MUSL_TRIPLE)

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

test: default crt0.o
	$(DMD) -betterC -c -version=$(VERSION) tests/tests.d -op -debug $(DMD_FLAGS) $(MUSL_TRIPLE)
	$(LD) -o tests.exe -static crt0.o stdio/printf.o string.o prng/rand.o stdarg.o exit/assert.o string/memcpy.o object.o posix/sys/writev.o tests/*.o #-macosx_version_min 10.7.0
	./tests.exe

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
