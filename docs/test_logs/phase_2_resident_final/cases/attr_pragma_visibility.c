#pragma GCC visibility push(default)
inline int f(void) { return 7; }
int call(void) { return f(); }
#pragma GCC visibility pop
