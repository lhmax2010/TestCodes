inline int f(int x) { return x + 1; }
int g(int x) { return __builtin_expect(f(x), 5) + 1; }
