static int state = 3;
__attribute__((visibility("default")))
inline int f(int x) { return x + state; }
int call(int x) { return f(x); }
