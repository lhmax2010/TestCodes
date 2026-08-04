inline int f(void) { return 11; }
int call_r5(void) { return f(); }
void *addr_r5(void) { return (void *)&f; }
