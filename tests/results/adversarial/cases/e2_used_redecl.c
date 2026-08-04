inline int f(void);
inline int f(void) __attribute__((used));
inline int f(void) { return 3; }
int call(void) { return f(); }
int main(void) { return call() == 3 ? 0 : 1; }
