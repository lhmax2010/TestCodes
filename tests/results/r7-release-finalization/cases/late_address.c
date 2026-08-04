inline int f(int n) { return n + 1; }
static int deferred_address_user(int n) {
  int (*fp)(int) = &f;
  return fp(n);
}
int call(int n) { return deferred_address_user(n); }
