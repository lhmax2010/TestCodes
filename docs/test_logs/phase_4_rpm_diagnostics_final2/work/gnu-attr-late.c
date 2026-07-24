inline int f(void) { static int state; return ++state; }
inline __attribute__((gnu_inline)) int f(void);
int caller(void) { return f(); }
