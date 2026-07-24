inline int f(void) { return 11; }
int call_1(void) { return f(); }
void *addr_1(void) { return (void *)&f; }
