extern int call_1(void);
extern void *addr_2(void);
int main(void) { return call_1() + (addr_2() != 0); }
