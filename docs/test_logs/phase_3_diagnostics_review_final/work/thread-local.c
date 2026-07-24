inline int f(void) {
  static _Thread_local int state;
  return ++state;
}
int caller(void) { return f(); }
