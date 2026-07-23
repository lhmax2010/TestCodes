__attribute__((section(".special"))) inline int f(void) { return 7; }
int g(void) { return f(); }
