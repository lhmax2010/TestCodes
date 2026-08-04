inline int f(int x) { return x + 1; }
static int f_impl(int x) { return x + 1; }
static void *f_resolver(void) { return (void *)f_impl; }
extern int f(int x) __attribute__((ifunc("f_resolver")));
int g(int x) { return f(x); }
