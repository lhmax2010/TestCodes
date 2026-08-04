inline int f(int x) { return x + 1; }
int (*saved)(int);
int call(int x) { saved = ({ f; }); return f(x); }
int main(void) { return call(41) == 42 && saved(1) == 2 ? 0 : 1; }
