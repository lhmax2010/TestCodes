extern int call_1(void), call_2(void);
int main(void) {
  int a = call_1(), b = call_2();
  return !(a == b && (a == 11 || a == 22));
}
