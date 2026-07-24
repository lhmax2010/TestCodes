#pragma weak f
__attribute__((used)) inline int f(void) { return 7; }
void *p = (void *)&f;
