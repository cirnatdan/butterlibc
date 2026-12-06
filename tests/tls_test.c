/* Minimal TLS test: a __thread variable accessed via local-exec %fs code,
 * plus a read of libbutterc.so's own D thread-local (errno) through
 * __tls_get_addr with the library's module id.
 * Build (Alpine/musl gcc, buttercc recipe, non-PIE; object goes in build/
 * so the tests/*.o glob in the Makefile test target never sees a second main):
 *   mkdir -p build
 *   gcc -O2 -fno-stack-protector -fno-builtin -no-pie -c tests/tls_test.c -o build/tls_test.o
 *   gcc -nostdlib -no-pie build/tls_test.o crt0.o -L. -lbutterc \
 *       -Wl,-R/home/dan/Projects/butterlibc -o build/tls_test
 * Run: LD_LIBRARY_PATH=. ./build/tls_test   (expect "counter=43 errno=0", exit 0)
 */
#include <stdio.h>

__thread int counter = 40;
__thread __attribute__((aligned(32))) int counter32 = 7; /* forces p_align=32 */

extern int getErrno(void); /* libbutterc.so: reads its TLS __erno via __tls_get_addr */

int main(void)
{
    counter += 3;   /* 43, stored in the TLS block that __init_tls set up */
    counter32 += 3; /* 10, exercises the 32-byte-aligned template */
    int e = getErrno();
    printf("counter=%d errno=%d counter32=%d\n", counter, e, counter32);
    return (counter == 43 && e == 0 && counter32 == 10) ? 0 : 1;
}
