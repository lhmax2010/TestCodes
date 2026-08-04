typedef int (*fp_t)(int);
inline int f(int x) { return x + 1; }
fp_t pick(fp_t p) { return p; }
int call(int x) { return pick(f)(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
