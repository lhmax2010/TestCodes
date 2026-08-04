#include <stdio.h>
extern int g(int);
extern void *slot;
extern int f(int);
int main(void) { printf("%d %d\n", g(10), slot == (void *)&f); return 0; }
