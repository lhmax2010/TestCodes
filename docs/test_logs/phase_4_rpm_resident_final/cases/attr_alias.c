int target(void) { return 7; }
extern int f(void) __attribute__((alias("target")));
int call(void) { return f(); }
