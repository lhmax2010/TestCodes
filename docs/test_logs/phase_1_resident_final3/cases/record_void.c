inline int f(void) { return 7; }
int g(void) { (void)f; return f(); }
