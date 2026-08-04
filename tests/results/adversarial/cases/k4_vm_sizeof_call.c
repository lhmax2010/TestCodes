inline int f(int x) { return x + 1; }
int call(int x) { return (int)sizeof(int[f(x)]) + f(0); }
int main(void) { return call(10) == 45 ? 0 : 1; }
