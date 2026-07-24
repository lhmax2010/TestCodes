extern int f(void);
inline int f(void) { static int state; return ++state; }
int caller(void) { return f(); }
