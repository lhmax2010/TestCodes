/* noinline 不在 R8 清单 → 照常改写；-O2 下出线调用须指向 f.c99if */
inline int f(int x) __attribute__((noinline));
inline int f(int x) { return x + 1; }
int g(int x) { return f(x) * 2; }
