#include "e1_header.h"
int call(int x) { return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
