extern __inline __attribute__((__gnu_inline__))
int f(int x) { return x + 1; }
int call(int x) { return f(x); }
