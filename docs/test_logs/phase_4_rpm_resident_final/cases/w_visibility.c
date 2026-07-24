__attribute__((visibility("default"))) inline int f(void) { return 7; }
int g(void) { return f(); }
