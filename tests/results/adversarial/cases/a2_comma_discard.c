/* (0, f) 逗号表达式丢弃函数指针值后直呼 */
inline int f(int x) { return x + 1; }
int g(int x) { (0, f); return f(x); }
