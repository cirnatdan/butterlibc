# pkgsrc Integration Support for butterlibc

This PR adds the ability to build pkgsrc packages against butterlibc, enabling the use of butterlibc as a drop-in replacement for the system C library in pkgsrc builds.

## Changes

### Core Library Changes
- **stdio/package.d**: Added Linux_Musl implementations of `fprintf`, `vfprintf`, and `fputs` to replace stubs that returned 0. These implementations use the internal `_vsnprintf` and `_putchar` functions from printf.d.

- **posix/sys/ioctl.d**: Added `extern(C) ioctl` implementation for Linux_Musl using the syscall interface. This was necessary because ascii uses ioctl internally, and the previous version only had declarations without implementations.

- **stdio/vfprintf.d**: Removed this file as it conflicted with the implementation in package.d (caused multiple definition errors during linking).

- **tls.d**: Added stub implementation of `__tls_get_addr` for glibc compatibility when linking with `-nostdlib`.

### Tooling
- **buttercc**: New compiler wrapper script that:
  - Uses `-nostdlib` to prevent linking with system libc
  - Links in butterlibc's crt0.o as the entry point
  - Includes musl headers path
  - Links against libbutterc.so

### Documentation
- **docs/pkgsrc.md**: Comprehensive guide covering:
  - Prerequisites
  - mk.conf configuration
  - buttercc wrapper setup
  - Building packages with USE_BUTTERLIBC
  - Troubleshooting guide

### External Configuration
- **/opt/pkg/etc/mk.conf**: Updated with proper bmake syntax for USE_BUTTERLIBC conditional (using `:Uno` modifier).

## Verification

The changes have been tested with `misc/ascii` from pkgsrc:

```bash
cd /opt/pkg/src/misc/ascii
bmake clean
USE_BUTTERLIBC=yes bmake

# Verify it's linked against butterlibc
ldd ./work/ascii-3.32/ascii
# Output includes: libbutterc.so => /usr/local/lib/libbutterc.so

# Run the program
LD_LIBRARY_PATH=/home/dan/Projects/butterlibc ./work/ascii-3.32/ascii
# Works correctly, displays ASCII table
```

## Known Limitations

- Only x86_64 Linux with Musl platform is currently supported
- Requires musl libc headers at `/usr/include/x86_64-linux-musl`
- Some stdio functions (fread, fwrite, fopen) are not yet implemented for Linux_Musl
- FILE stream operations may not work correctly for all use cases
- Packages requiring advanced libc features will not work

## Related Issues

This PR addresses the ability to build pkgsrc packages against butterlibc, which was previously blocked by:
1. Multiple definition errors (fprintf, vfprintf, fputs)
2. Missing ioctl implementation
3. mk.conf syntax incompatibility with bmake
4. Missing compiler wrapper script

## Testing

- [x] butterlibc builds successfully with `bmake all`
- [x] libbutterc.so has no undefined symbols (except main)
- [x] `misc/ascii` builds with USE_BUTTERLIBC=yes
- [x] `misc/ascii` runs correctly and produces expected output
- [x] `ldd` confirms ascii is linked against libbutterc.so
