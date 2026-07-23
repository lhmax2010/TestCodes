#pragma weak f
inline int f(void) { return 7; }
int call(void) { return f(); }
