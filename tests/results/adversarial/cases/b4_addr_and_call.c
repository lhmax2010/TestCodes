inline int f(int x) { return x + 1; }
int (*saved)(int) = f;
int call(int x) { return saved(x) + f(0); }
int main(void) { return call(41) == 43 ? 0 : 1; }
