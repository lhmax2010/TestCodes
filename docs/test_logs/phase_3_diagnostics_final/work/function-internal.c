static int helper(void) { return 7; }
inline int f(void) { return helper(); }
int caller(void) { return f(); }
