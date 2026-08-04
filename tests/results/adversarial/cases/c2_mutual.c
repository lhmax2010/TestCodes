inline int h(int n);
inline int f(int n) { return n > 0 ? h(n - 1) + 1 : 0; }
inline int h(int n) { return n > 0 ? f(n - 1) + 1 : 0; }
int main(void) { return f(6) == 6 ? 0 : 1; }
