#pragma weak f
inline int f(int x) { return x + 1; }
void *address(void) { return (void *)&f; }
int call(int x) { return f(x); }
