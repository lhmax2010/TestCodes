extern inline int f(void) { return 22; }
int call_r3(void) { return f(); }
void *addr_r3(void) { return (void *)&f; }
