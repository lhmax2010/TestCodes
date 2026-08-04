/* if(0){p=f;} 常量假分支取址（运行期不求值）后直呼 */
inline int f(int x) { return x + 1; }
int g(int x) { void *p = 0; if (0) { p = (void *)f; } return f(x) + (p != 0); }
