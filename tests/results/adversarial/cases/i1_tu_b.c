inline int f(int x) { return x + 1; }
int a_fn(int);
int b_fn(int x) { return f(x) + 1; }
int main(void) { return (a_fn(41) == 42 && b_fn(41) == 43) ? 0 : 1; }
