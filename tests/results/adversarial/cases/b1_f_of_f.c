inline int f(int (*p)(int)) { return p == 0 ? 5 : 0; }
int call(void) { return f(f); }
int main(void) { return call() == 0 ? 0 : 1; }
