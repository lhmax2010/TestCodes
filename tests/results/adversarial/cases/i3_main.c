int a_fn(int);
int b_fn(int);
int main(void) { return (a_fn(41) == 42 && b_fn(41) == 43) ? 0 : 1; }
