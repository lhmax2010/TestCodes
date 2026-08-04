/* weak 属性散在第二声明：Clang redecls 遍历应命中 */
inline int f(int x);
inline int f(int x) __attribute__((weak));
inline int f(int x) { return x + 1; }
int g(int x) { return f(x); }
