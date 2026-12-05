/* Minimal TLS test: a __thread variable accessed via local-exec %fs code.
 * Build (Alpine/musl gcc, buttercc recipe, non-PIE; object goes in build/
 * so the tests/*.o glob in the Makefile test target never sees a second main):
 *   gcc -O2 -fno-stack-protector -fno-builtin -no-pie -c tests/tls_test.c -o build/tls_test.o
 *   gcc -nostdlib -no-pie build/tls_test.o crt0.o -L. -lbutterc \
 *       -Wl,-R/home/dan/Projects/butterlibc -o build/tls_test
 * Run: LD_LIBRARY_PATH=. ./build/tls_test   (expect "counter=43", exit 0)
 */
#include <stdio.h>

__thread int counter = 40;

int main(void)
{
    counter += 3; /* 43, stored in the TLS block that __init_tls set up */
    printf("counter=%d\n", counter);
    return counter == 43 ? 0 : 1;
}
