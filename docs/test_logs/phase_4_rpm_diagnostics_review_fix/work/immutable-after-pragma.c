static const int state = 7;
inline int f(void) { return state; }
#pragma clang diagnostic ignored "-Wunused-variable"
int caller(void) { return f(); }
