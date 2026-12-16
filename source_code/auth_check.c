#include <stdio.h>

// Retorna 1 se as strings forem iguais, e 0 caso contrário
int custom_streq(const char *str1, const char *str2) {
    int i = 0;

    while (str1[i] != '\0' && str2[i] != '\0') {
        if (str1[i] != str2[i]) {
            return 0;
        }
        i++;
    }

    // Só são iguais se ambas terminaram no mesmo índice
    return (str1[i] == '\0' && str2[i] == '\0') ? 1 : 0;
}

int main(void) {
    const char *key = "bisbilhotecos";
    char input[14]; // 13 chars + '\0'

    if (scanf("%13s", input) != 1) {
        printf("Acesso Negado!\n");
        return 1;
    }

    if (custom_streq(input, key)) {
        printf("Acesso Permitido.\n");
    } else {
        printf("Acesso Negado!\n");
    }

    return 0;
}
