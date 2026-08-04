inline int f(int x) { return x + 1; }
int call(int x) { return f(x); }
int main() { return call(41) == 42 ? 0 : 1; }
