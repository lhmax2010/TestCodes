inline int f(int x) { return x + 1; }
__typeof__(f) *typed_function;
int call(int x) { return f(x); }
