/* f(0, f, f) 多参数位取址 */
inline int f(int x, const void *a, const void *b) { return x + (a != 0) + (b != 0); }
int g(void) { return f(0, (const void *)f, (const void *)f); }
