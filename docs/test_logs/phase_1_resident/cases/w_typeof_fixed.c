inline int f(void) { return 7; }
__typeof__(f) *p = (__typeof__(f) *)1; int g(void) { return f(); }
