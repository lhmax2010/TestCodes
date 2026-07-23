#pragma weak f
__attribute__((visibility("default"),used,section(".x")))
inline int f(void) { return 7; }
void *p = (void *)&f;
