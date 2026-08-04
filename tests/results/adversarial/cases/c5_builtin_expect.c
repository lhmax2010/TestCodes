inline int f(int x) { return x + 1; }
int call(int x) { return __builtin_expect(f(x) > 40, 1) ? f(x) : 0; }
int main(void) { return call(41) == 42 ? 0 : 1; }
