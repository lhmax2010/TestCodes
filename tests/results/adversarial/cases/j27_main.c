extern int call1(int);
extern int call2(int);
extern void *take_addr(void);
extern int f(int);
int main(void) { return (call1(1) == 2 && call2(1) == 4 && take_addr() == (void *)&f) ? 0 : 1; }
