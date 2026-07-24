inline int f(int x) { return x + 1; }
int metadata(void) { return sizeof(&f); }
int call(int x) { return f(x); }
