inline void f(void) __attribute__((constructor));
inline void f(void) {}
void g(void) { f(); }
