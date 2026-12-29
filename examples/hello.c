#include <stdio.h>

int main(void) {
    char name[64];
    printf("Enter your name: ");
    if (scanf("%63s", name) == 1) {
        printf("Hello, %s! Welcome to VS Code with the Code::Blocks runner.\n", name);
    }
    return 0;
}
