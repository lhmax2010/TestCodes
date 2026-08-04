#pragma GCC visibility push(hidden)
inline int f(int x) { return x + 1; }
int neighbor(int x) { return x - 1; }
#pragma GCC visibility pop
int call(int x) { return f(x) + neighbor(0); }
int main(void) { return call(41) == 41 ? 0 : 1; }
