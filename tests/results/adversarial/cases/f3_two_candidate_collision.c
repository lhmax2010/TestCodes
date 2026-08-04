inline int f(void) { return 1; }
inline int g(void) __asm__("f");
inline int g(void) { return 2; }
int call(void) { return f() + g(); }
int main(void) { return call() == 3 ? 0 : 1; }
