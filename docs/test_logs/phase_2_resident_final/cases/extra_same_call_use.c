typedef int (*fp)(void *);
inline int f(void *p) { return p ? f((void *)f) : 0; }
int g(void) { return f(0); }
