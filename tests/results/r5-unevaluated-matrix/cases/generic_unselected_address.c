inline int f(int x) { return x + 1; }
int call(int x) {
  return _Generic(x, int: f(x), default: (int)(long)&f);
}
