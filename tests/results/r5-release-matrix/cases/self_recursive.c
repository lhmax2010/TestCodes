inline int f(int n) {
  return n > 0 ? n + f(n - 1) : 0;
}
int call(int n) { return f(n); }
