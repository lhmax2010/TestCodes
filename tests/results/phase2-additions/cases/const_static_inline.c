static const int c = 1;
inline int f(void) { return c; }
int g(void) { return f(); }
