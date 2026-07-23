__attribute__((visibility("hidden"))) inline int f(void) { return 7; }
int call(void) { return f(); }
