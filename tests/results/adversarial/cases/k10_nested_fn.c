inline int f(int x) { return x + 1; }
int call(int x) { auto int nested(int); int nested(int y) { return f(y); } return nested(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
