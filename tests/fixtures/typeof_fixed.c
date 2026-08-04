inline int f(int x) { return x + 1; }
__typeof__(f) *typed_function = (__typeof__(f) *)1;
int probe(void) { return f(1); }
