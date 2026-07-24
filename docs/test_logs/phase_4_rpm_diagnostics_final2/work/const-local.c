inline int f(void) { static const int state = 7; return state; }
int caller(void) { return f(); }
