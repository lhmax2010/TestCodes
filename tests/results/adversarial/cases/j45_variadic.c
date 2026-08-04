inline int f(int x, ...) { return x + 1; }
int g(int x) { return f(x, x + 1, x + 2); }
