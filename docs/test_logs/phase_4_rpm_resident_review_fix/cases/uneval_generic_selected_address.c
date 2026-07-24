inline int f(int x) { return x + 1; }
long chosen_address(void) {
  return _Generic(1, int: (long)&f, default: 0L);
}
int call(int x) { return f(x); }
