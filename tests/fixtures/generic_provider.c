int f(void)
{
  return 1;
}

volatile int qemu_data_anchor = 1;

void *provider_address(void)
{
  return (void *)&f;
}
