__attribute__((section(".resident"))) inline int f(void) { return 7; }
int call(void) { return f(); }
