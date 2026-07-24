inline int f(void) { static int state; return ++state; }
int (*address)(void) = f;
int caller(void) { return f(); }
