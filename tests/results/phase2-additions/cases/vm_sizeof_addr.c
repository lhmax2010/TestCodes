extern int n;
inline int f(void) { return 1; }
int g(void) { int a[(f, n)]; return sizeof(a); }
