inline int f(void) { return 5; }
extern int g(void) __attribute__((alias("f")));
int call(void) { return g(); }
int main(void) { return call() == 5 ? 0 : 1; }
