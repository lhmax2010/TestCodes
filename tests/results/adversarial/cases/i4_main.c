inline int f(int x) { return x + 1; }
extern int trigger(void);
extern int lib_use(int);
int main(void) { return (f(10) == 11 && trigger() == 42 && lib_use(10) == 12) ? 0 : 1; }
