extern int call_1(void), call_2(void);
int main(void) { return !(call_1() * 10 + call_2() == 33); }
