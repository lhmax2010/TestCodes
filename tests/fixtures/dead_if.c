inline int f(int x) { return x + 1; }
int call(int x) {
  if (0) {
    int (*p)(int) = f;
    return p(x);
  }
  return f(x);
}
