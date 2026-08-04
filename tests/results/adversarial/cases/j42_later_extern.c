/* 定义之后 extern 声明 → R3 后翻 → 外部定义 */
inline int f(int x) { return x + 1; }
extern int f(int x);
int g(int x) { return f(x); }
