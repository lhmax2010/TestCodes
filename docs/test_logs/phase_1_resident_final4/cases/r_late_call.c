inline int a(int x) { return x + 1; }
inline int b(int x) { return a(x) + 2; }
int g(int x) { return b(x); }
