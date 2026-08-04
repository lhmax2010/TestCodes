inline int f(void) { return 7; }
void *volatile p = (void *)&f;
int g(void) { return p != 0; }
