int collision(void) __asm__("f.c99if");
int collision(void) { return 2; }
inline int f(void) __attribute__((noinline));
inline int f(void) { return 1; }
int g(void) { return f() + collision(); }
