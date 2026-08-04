inline int f(int x) __attribute__((noinline));
inline int f(int x) { return x + 1; }
int call(int x) { return f(x) + f(x + 1); }
int main(void) { return call(20) == 43 ? 0 : 1; }
