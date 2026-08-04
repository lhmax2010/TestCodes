/* f 取址(退出) + h 纯直呼(改写?)：检验逐函数粒度 vs TU 级退出 */
inline int f(int x) { return x + 1; }
inline int h(int x) { return x + 2; }
void *sink;
void taker(void) { sink = (void *)&f; }
int g(int x) { return f(x) + h(x); }
