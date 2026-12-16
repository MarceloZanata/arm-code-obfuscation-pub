#include <stdio.h>
#include <stdlib.h>

int main(void) {
    int limit = 100000;
    if (scanf("%d", &limit) != 1 || limit < 2)
        limit = 100000;
    
    // 0 = primo, 1 = composto
    unsigned char *is_composite = (unsigned char*)calloc((size_t)limit + 1, sizeof(unsigned char));
    if (!is_composite)
        return 1;
    
    is_composite[0] = 1;
    is_composite[1] = 1;

    for (int p = 2; p * p <= limit; p++)
        if (!is_composite[p])
            for (int multiple = p * p; multiple <= limit; multiple += p)
                is_composite[multiple] = 1;

    int prime_count = 0;
    long long prime_sum = 0;

    for (int i = 2; i <= limit; i++)
        if (!is_composite[i]) {
            prime_count++;
            prime_sum += i;
        }
    
    printf("Limite: %d | Primos: %d | Soma: %d\n", limit, prime_count, prime_sum);

    free(is_composite);
    return 0;
}