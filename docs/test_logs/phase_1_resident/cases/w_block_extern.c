inline int f(void) { return 7; }
int g(void) { extern int f(void); return f(); }
