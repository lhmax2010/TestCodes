/* 文件作用域初始化器常量引用 → 双侧退出 */
inline int f(int x) { return x + 1; }
void *slot = (void *)&f;
int g(int x) { return f(x); }
