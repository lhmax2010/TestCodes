static const int first_state = 1;
static const int second_state = 2;
inline int first(void) { return first_state; }
#pragma clang diagnostic ignored "-Wunused-variable"
inline int second(void) { return second_state; }
#pragma clang diagnostic warning "-Wunused-variable"
int caller(void) { return first() + second(); }
