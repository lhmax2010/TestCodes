inline int f(int x) { return x + 1; }
int call(int x) { int (*p)(int) = (0, f); return p(x) + f(0); }
int main(void) { return call(41) == 43 ? 0 : 1; }
