#include <stdio.h>
extern int g(int);
int main(void) { printf("%d\n", g(10)); return 0; }
