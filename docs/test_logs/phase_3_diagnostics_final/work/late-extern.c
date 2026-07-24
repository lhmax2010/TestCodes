inline int f(void) { static int state; return ++state; }
extern int f(void);
int caller(void) { return f(); }
