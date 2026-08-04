inline int f(void) { return 2; }
int a_fn(void);
int b_fn(void) { return f(); }
int main(void) { return a_fn() * 10 + b_fn(); }
