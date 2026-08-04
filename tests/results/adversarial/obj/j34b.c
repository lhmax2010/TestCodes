int g(int x) { extern int f(int); return f(x); }
inline int f(int x) { return x + 1; }
