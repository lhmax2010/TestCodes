static int s;
inline int f(void) { return s++; }
int g(void) { return f(); }
