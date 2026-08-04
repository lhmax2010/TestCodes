inline int f(void) __asm__("h");
inline int f(void) { return 21; }
int call(void) { return f(); }
int main(void) { return call() == 21 ? 0 : 1; }
