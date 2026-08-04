inline int f(int x);
int call(int x) { return f(x); }
inline int f(int x) { return x + 1; }
int main(void) { return call(41) == 42 ? 0 : 1; }
