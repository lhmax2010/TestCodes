extern int consume(int (*)(int));
inline int f(int x) { return x + 1; }
int probe(void) {
  int n = sizeof(int[consume(f)]);
  return n + f(1);
}
