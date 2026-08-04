/* #pragma weak 落地的 weak：Clang redecls/TU-final 生效态 → weak 退出 */
inline int f(int x) { return x + 1; }
#pragma weak f
int g(int x) { return f(x); }
