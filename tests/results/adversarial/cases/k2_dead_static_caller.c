inline int f(int x) { return x + 1; }
static int dead(int x) { return f(x); }
int main(void) { return 0; }
