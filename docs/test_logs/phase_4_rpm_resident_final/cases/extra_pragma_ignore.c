#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wc99-inline-fallback"
inline int f(void) { return 7; }
#pragma clang diagnostic pop
int g(void) { return f(); }
