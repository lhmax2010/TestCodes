inline int f(int x) { return x + 1; }
int call(int x) {
  (void)f;
  return f(x);
}
