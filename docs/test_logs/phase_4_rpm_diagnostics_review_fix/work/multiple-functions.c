static const int first_state = 1;
static const int second_state = 2;
inline int first(void) { return first_state; }
inline int second(void) { return second_state; }
int caller(void) { return first() + second(); }
