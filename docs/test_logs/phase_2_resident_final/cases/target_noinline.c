__attribute__((noinline)) inline int f(void) { return 7; }
int call(void) { return f(); }
