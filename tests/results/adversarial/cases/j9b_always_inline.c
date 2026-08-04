inline int f(int x) __attribute__((always_inline));
inline int f(int x) { return x + 1; }
int g(int x) { return f(x) * 2; }
