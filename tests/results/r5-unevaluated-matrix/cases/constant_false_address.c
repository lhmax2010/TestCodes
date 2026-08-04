inline int f(int x) { return x + 1; }
int hidden_address(void) { return 0 ? (int)(long)&f : 0; }
int call(int x) { return f(x); }
