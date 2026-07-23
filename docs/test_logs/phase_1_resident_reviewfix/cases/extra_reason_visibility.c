__attribute__((visibility("hidden"),section(".x")))
inline int f(void) { return 7; }
void *p = (void *)&f;
