inline int f(void) { return 1; }
void *p __asm__("llvm.global.annotations") = (void *)&f;
int g(void) { return f(); }
