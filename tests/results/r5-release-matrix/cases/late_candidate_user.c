inline int a(int n) { return n + 1; }
inline int b(int n) { return a(n) + 2; }
int call(int n) { return b(n); }
