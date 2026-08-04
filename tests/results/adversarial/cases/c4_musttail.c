inline int f(int x) { return x + 1; }
int call(int x) { __attribute__((musttail)) return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
