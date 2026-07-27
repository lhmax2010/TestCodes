inline int f(int x, ...)
{
  return x;
}

int g(void)
{
  return f(0, f);
}
