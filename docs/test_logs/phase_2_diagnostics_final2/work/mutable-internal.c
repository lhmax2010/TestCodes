static int state;
inline int f(void) { return ++state; }
int caller(void) { return f(); }
