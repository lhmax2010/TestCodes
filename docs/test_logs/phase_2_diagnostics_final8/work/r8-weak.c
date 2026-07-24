inline __attribute__((weak)) int f(void) {
  static int state;
  return ++state;
}
int caller(void) { return f(); }
