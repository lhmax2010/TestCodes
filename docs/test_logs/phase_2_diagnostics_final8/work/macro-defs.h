#define DEFINE_MACRO_FUNCTION \\
  inline int macro_function(void) { static int state; return ++state; }
