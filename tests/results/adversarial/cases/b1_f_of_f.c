#include <stddef.h>
typedef int (*fp_t)(void*);
inline int f(fp_t p) { return p == 0 ? 5 : p(NULL); }
int call(void) { return f((fp_t)f); }
int main(void) { return call() == 5 ? 0 : 1; }
