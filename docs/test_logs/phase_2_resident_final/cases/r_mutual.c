static int helper(int);
inline int f(int x) { return x ? helper(x - 1) : 1; }
static int helper(int x) { return x ? f(x - 1) : 2; }
int g(void) { return f(4); }
