inline int f(void) { return 9; }
#pragma weak f
int call(void) { return f(); }
int main(void) { return call() == 9 ? 0 : 1; }
