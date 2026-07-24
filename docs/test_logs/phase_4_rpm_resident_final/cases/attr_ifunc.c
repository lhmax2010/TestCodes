static int impl(void) { return 7; }
static void *resolve_f(void) { return (void *)impl; }
int f(void) __attribute__((ifunc("resolve_f")));
int call(void) { return f(); }
