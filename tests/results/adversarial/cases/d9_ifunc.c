static int impl(void) { return 11; }
static void *resolve_f(void) { return (void *)impl; }
inline int f(void) __attribute__((ifunc("resolve_f")));
int call(void) { return f(); }
int main(void) { return call() == 11 ? 0 : 1; }
