int h(int x);
int f(int x) { return x > 0 ? h(x - 1) + 1 : 0; }
int h(int x) { return x > 0 ? f(x - 1) + 2 : 0; }
