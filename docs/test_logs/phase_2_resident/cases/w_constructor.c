__attribute__((constructor)) inline void f(void) {}
int g(void) { f(); return 0; }
