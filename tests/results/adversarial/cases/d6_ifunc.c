/* ifunc 落地尝试（预期双侧可能直接拒于 Sema=基线响亮失败记录） */
inline int f(int x);
static int f_impl(int x) { return x + 1; }
static void *f_resolver(void) { return (void *)f_impl; }
inline int f(int x) __attribute__((ifunc("f_resolver")));
int g(int x) { return f(x); }
