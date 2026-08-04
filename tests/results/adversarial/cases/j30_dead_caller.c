/* 唯一调用者是不会发射的 static 函数：Clang 视为无引用；GCC 前端已计数 */
inline int f(int x) { return x + 1; }
static int dead(int x) { return f(x); }
int g(int x) { return x * 3; }
