extern void *p __asm__("llvm.global.annotations");
int f(void) { return 2; }
int g(void);
int main(void) { return !((p == (void *)&f) && g() == 2); }
