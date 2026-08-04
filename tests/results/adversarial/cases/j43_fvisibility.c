/* -fvisibility=hidden 命令行（非字面属性）→ 不退出，改写强制 hidden */
inline int f(int x) { return x + 1; }
int g(int x) { return f(x); }
