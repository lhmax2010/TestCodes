int f(int (*p)(int)) { return p == 0 ? 5 : 0; }
