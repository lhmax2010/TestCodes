/* 块作用域 extern 声明（定义之后）：不参与 R3 → 仍是候选 */
inline int f(int x) { return x + 1; }
int g(int x) { extern int f(int); return f(x); }
