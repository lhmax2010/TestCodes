/* musttail 直呼仍是直呼 → 应改写且尾调用形态保留（Clang;GCC14 不支持该属性=基线记录） */
inline int f(int x) { return x + 1; }
int g(int x) { __attribute__((musttail)) return f(x); }
