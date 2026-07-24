inline int f(int x) { return x + 1; }
int metadata(void) { return sizeof(&f); }
int probe(void) { return metadata() + f(1); }
