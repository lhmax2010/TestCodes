inline int f(int x) __attribute__((visibility("hidden")));
inline int f(int x) { return x + 1; }
int g(int x) { return f(x); }
