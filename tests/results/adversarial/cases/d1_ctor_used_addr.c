inline void f(void) __attribute__((constructor, used));
inline void f(void) { }
void (*saved)(void) = f;
void call(void) { f(); }
int main(void) { return 0; }
