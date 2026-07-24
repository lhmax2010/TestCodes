__attribute__((visibility("internal"))) inline int f(void) { return 7; }
int call(void) { return f(); }
