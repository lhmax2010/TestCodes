extern int f(void), call_1(void), call_2(void);
extern void *addr_2(void);
int main(void) {
  return !(call_1() == 11 && call_2() == 22 && addr_2() == (void *)&f);
}
