#pragma clang diagnostic error "-Wc99-inline-static"
static const int state = 7;
inline int f(void) { return state; }
int caller(void) { return f(); }
