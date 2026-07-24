static int state;
inline int f(void) { extern int state; return ++state; }
int caller(void) { return f(); }
