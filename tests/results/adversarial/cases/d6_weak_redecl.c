inline int f(void);
inline int f(void) __attribute__((weak));
inline int f(void) { return 9; }
int call(void) { return f(); }
int main(void) { return call() == 9 ? 0 : 1; }
