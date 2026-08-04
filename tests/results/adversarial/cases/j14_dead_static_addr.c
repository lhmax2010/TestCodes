/* 取址仅出现在从不发射的 static 函数体内：GCC 前端计数→退出；Clang CodeGen 不可见→改写？ */
inline int f(int x) { return x + 1; }
static void helper(void) { void *p = (void *)&f; (void)p; }
int g(int x) { return f(x); }
