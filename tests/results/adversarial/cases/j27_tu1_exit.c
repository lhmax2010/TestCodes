/* TU1：f 取址 → 退出 → 基线 UND f */
inline int f(int x) { return x + 1; }
void *take_addr(void) { return (void *)&f; }
int call1(int x) { return f(x); }
