int trap(void) __asm__("f.c99if");
int trap(void) { return 9; }
inline int f(void) { return 7; }
int g(void) { return f() + trap(); }
