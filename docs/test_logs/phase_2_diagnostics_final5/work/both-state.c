static int mutable_state;
static const int immutable_state = 7;
inline int f(void) {
  static int local_state;
  return ++local_state + ++mutable_state + immutable_state;
}
int caller(void) { return f(); }
