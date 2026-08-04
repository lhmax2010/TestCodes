/* 同 TU 一改写一退出：审计+exclusion 各一发 */
inline int f(int x) { return x + 1; }
inline int hh(int x) { return x + 2; }
void *sink;
void taker(void) { sink = (void *)&hh; }
int g(int x) { return f(x) + hh(x); }
