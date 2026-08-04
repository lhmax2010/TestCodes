inline int f(int x) { return x + 1; }
int call(int x) { int s = (int)sizeof(f(0)); return f(x) + s; }
int main(void) { return call(38) == 43 ? 0 : 1; }
