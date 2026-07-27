inline void f(void) __attribute__((constructor));

inline void f(void)
{
}

void (*saved)(void) = f;

void call(void)
{
  f();
}
