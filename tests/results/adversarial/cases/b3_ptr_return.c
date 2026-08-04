/* g(f)()：f 经参数位传给 g，返回的函数指针被调——f 的唯一引用是参数位 */
int (*hsel(int (*p)(int)))(int) { return p; }
inline int f(int x) { return x + 1; }
int g(void) { return hsel(f)(3); }
