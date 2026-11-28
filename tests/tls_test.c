/* Minimal TLS test: a __thread variable accessed via local-exec %fs code.
 * Build (Alpine/musl gcc, buttercc recipe, non-PIE):
 *   gcc -O2 -fno-stack-protector -fno-builtin -no-pie -c tests/tls_test.c
 *   gcc -nostdlib -no-pie tests/tls_test.o crt0.o -L. -lbutterc \
 *       -Wl,-R/home/dan/Projects/butterlibc -o tests/tls_test
 * Run: LD_LIBRARY_PATH=. ./tests/tls_test   (expect "counter=43", exit 0)
 */
#include <stdio.h>

__thread int counter = 40;

int main(void)
{
    counter += 3; /* 43, stored in the TLS block that __init_tls set up */
    printf("counter=%d\n", counter);
    return counter == 43 ? 0 : 1;
}
