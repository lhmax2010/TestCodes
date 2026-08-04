/* pragma visibility(default) 区域内候选：改写仍强制 hidden（W4 回归面） */
#pragma GCC visibility push(default)
inline int f(int x) { return x + 1; }
#pragma GCC visibility pop
int g(int x) { return f(x); }
