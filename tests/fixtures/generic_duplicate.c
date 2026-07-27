typedef int (*fp_t)(void);

fp_t saved;

inline int f(void)
{
  return 1;
}

int g(void)
{
  return _Generic(0, int: (saved = f, f()));
}
