inline int f(void)
{
  return 1;
}

int g(int n)
{
  return sizeof(int[n + (1 ? 0 : f())]);
}
