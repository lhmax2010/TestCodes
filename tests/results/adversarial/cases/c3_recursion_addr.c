inline int f(int n) { int (*p)(int) = f; return n > 1 ? n * p(n - 1) : 1; }
int main(void) { return f(5) == 120 ? 0 : 1; }
