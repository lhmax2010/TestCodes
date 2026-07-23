#define _FORTIFY_SOURCE 2
#include <string.h>
int copy_first(char *dst, const char *src) {
  strcpy(dst, src);
  return dst[0];
}
