#pragma clang diagnostic error "-Wc99-inline-static"
inline int f(void) { static int state; return ++state; }
int caller(void) { return f(); }
