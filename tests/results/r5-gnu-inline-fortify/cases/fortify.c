#include <stdio.h>
#include <string.h>

int fortified_copy_and_format(char *out, const char *in, unsigned long n) {
  char local[64];
  if (n > sizeof(local) - 1)
    n = sizeof(local) - 1;
  memcpy(local, in, n);
  local[n] = 0;
  return sprintf(out, "%s", local);
}
