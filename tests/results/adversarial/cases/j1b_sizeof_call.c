inline int f(int x) { return x + 1; }
int g(int x) { return (int)sizeof(f(0)) + f(x); }
