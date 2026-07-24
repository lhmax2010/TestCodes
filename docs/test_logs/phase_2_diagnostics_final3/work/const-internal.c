static const int state = 7;
inline int f(void) { return state; }
int caller(void) { return f(); }
