#include <stdio.h>
extern int g(int);
extern void taker(void);
extern void *sink;
extern int f(int);
int main(void) { taker(); printf("%d %d\n", g(10), sink == (void *)&f); return 0; }
