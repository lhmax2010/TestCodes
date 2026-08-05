#include <stddef.h>
typedef int (*fp_t)(void*);
int f(fp_t p) { return p == 0 ? 5 : p(NULL); }
