/* TU2：f 纯直呼 → 改写 f.c99if */
inline int f(int x) { return x + 1; }
int call2(int x) { return f(x) * 2; }
