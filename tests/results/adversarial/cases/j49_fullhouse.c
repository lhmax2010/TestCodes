/* 全原因叠加：weak+used+section+取址 → 规范序 weak,used,section,address-taken */
inline int f(int x) __attribute__((weak, used, section(".mysec")));
inline int f(int x) { return x + 1; }
void *slot = (void *)&f;
int g(int x) { return f(x); }
