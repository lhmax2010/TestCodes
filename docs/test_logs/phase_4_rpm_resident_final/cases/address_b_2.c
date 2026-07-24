extern inline int f(void) { return 22; }
int call_2(void) { return f(); }
void *addr_2(void) { return (void *)&f; }
