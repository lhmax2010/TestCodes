inline int f(int x) { return x + 1; }
static int deferred_address_user(int x) {
  int (*fp)(int) = &f;
  return fp(x);
}
int g(int x) { return deferred_address_user(x); }
