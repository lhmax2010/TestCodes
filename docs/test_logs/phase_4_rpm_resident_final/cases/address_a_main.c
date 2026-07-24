extern int f(void), call_1(void), call_2(void);
extern void *addr_1(void), *addr_2(void);
int main(void) {
  return !(call_1() == 22 && call_2() == 22 &&
           addr_1() == addr_2() && addr_1() == (void *)&f);
}
