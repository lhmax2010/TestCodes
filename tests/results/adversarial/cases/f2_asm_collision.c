int z(void) __asm__("h.c99if");
int z(void) { return 2; }
inline int f(void) __asm__("h");
inline int f(void) { return 21; }
int call(void) { return f() + z(); }
