extern inline int f(void) __attribute__((gnu_inline));
inline int f(void) { static int state; return ++state; }
int caller(void) { return f(); }
