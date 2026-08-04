static int helper(int n);
inline int f(int n) {
  return n > 0 ? helper(n - 1) : 1;
}
static int helper(int n) {
  return n > 0 ? f(n - 1) : 2;
}
int call(int n) { return f(n); }
