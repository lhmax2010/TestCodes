inline int f(int x, ...) { return x; }
int call(void) { return f(7, f, f); }
int main(void) { return call() == 7 ? 0 : 1; }
