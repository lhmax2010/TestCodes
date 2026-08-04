static int (*seen)(int) = (int (*)(int))1;
int f(int x) { return x + 10; }
int consume(int (*fn)(int)) {
  seen = fn;
  return 3;
}
int identity(void) { return seen == &f; }
