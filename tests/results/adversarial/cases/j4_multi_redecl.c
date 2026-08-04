inline int f(int x);
inline int f(int x) { return x + 1; }
inline int f(int x);
inline int f(int x);
int call(int x) { return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
