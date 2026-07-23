inline int f(int x) { return x + 1; }
int call(int x) {
  return _Generic(x, default: (int)(long)&f, int: f(x));
}
