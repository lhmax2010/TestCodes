inline __attribute__((used)) int f(void) {
  static int state;
  return ++state;
}
int (*address)(void) = f;
