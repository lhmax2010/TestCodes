inline int f(void) { return 7; }
void *p; int g(void) { if (0) p = (void *)&f; return f(); }
