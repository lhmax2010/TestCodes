extern int consume(int (*)(int));
inline int f(int x) { return x + 1; }
int probe(void) {
  __typeof__(int[consume(f)]) value;
  return sizeof(value) + f(1);
}
