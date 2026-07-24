__attribute__((annotate("resident"))) inline int f(int x) { return x + 1; }
int g(int x) { return f(x); }
