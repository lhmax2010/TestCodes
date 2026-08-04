/* 字面 weak 属性：GCC 拒绝 weak-on-inline(警告+丢弃)→生效态非 weak→照常兜底；Clang 接受→R8 退出（§3.8② 记录格） */
inline int f(int x) __attribute__((weak));
inline int f(int x) { return x + 1; }
int g(int x) { return f(x); }
