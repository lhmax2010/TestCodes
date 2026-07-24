#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wc99-inline-static"
inline int ignored_function(void) { static int s; return ++s; }
#pragma clang diagnostic pop
inline int warned_function(void) { static int s; return ++s; }
int caller(void) { return ignored_function() + warned_function(); }
