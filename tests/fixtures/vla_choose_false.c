inline int f(void)
{
  return 1;
}

int g(int n)
{
  return sizeof(int[n + __builtin_choose_expr(1, 0, f())]);
}
