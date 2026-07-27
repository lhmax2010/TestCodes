typedef int (*fp_t)(int, ...);

int f(int x, ...)
{
  __builtin_va_list args;
  __builtin_va_start(args, x);
  fp_t passed = __builtin_va_arg(args, fp_t);
  __builtin_va_end(args);
  return passed == &f ? x + 7 : 99;
}

void *provider_address(void)
{
  return (void *)&f;
}
