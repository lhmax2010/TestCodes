inline int f(int x) { return x + 1; }
inline int g(int x) { return x + 2; }
int (*saved)(int) = f;
int call(int x) { return g(x) + saved(0); }
int main(void) { return call(40) == 43 ? 0 : 1; }
