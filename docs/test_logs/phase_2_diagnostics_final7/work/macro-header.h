#define INLINE_BODY static int state; return ++state
inline int macro_function(void) { INLINE_BODY; }
