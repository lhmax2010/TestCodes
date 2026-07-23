
inline int f(void) { return 7; }
int call(void) { return f(); }
void *addr(void) { return (void *)&f; }
