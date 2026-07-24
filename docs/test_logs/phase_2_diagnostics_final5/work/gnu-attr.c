extern __inline __attribute__((__gnu_inline__)) int f(void) {
  static int state;
  return ++state;
}
int caller(void) { return f(); }
