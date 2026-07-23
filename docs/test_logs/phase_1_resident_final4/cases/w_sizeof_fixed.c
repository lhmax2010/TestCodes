inline int f(void) { return 7; }
int g(void) { return sizeof(&f) + f(); }
