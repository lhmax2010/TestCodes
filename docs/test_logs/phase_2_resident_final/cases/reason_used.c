__attribute__((used))
inline int f(int x) {
  static int local_state;
  return x + ++local_state;
}
int call(int x) { return f(x); }
