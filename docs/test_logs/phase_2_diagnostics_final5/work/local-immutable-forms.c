typedef const int const_int;
inline int f(void) {
  static const int values[] = {1, 2, 3};
  static const_int scalar = 4;
  return values[0] + scalar;
}
int caller(void) { return f(); }
