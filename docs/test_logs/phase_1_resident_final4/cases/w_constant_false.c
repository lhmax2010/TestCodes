inline int f(void) { return 7; }
int g(void) { return (0 ? (int)(long)&f : 0) + f(); }
