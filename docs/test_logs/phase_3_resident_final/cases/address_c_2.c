inline int f(void) { return 33; }
void *volatile f_address = (void *)&f;
void *addr_2(void) { return f_address; }
