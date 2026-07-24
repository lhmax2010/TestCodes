inline int f(void) { return 7; }
int g(void) { return _Generic(1, int: f(), default: (int)(long)&f); }
