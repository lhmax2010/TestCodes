/* typeof(f) 声明指针但不取址 → 不退出 */
inline int f(int x) { return x + 1; }
int g(int x) { typeof(f) *p = 0; return f(x) + (p != 0); }
