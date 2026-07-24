inline int f(int x) { return x ? f(x - 1) + 1 : 0; }
int g(void) { return f(3); }
