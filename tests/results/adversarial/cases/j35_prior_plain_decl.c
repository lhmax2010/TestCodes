/* 文件作用域非 inline 声明在先 → R3 外部定义（非候选） */
int f(int);
inline int f(int x) { return x + 1; }
int g(int x) { return f(x); }
