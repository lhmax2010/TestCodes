int target(void)
{
  return 1;
}

extern int f(void) __attribute__((alias("target")));

int call(void)
{
  return f();
}
