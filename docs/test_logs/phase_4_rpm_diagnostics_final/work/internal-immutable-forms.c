typedef const int const_int;
static const int values[] = {1, 2, 3};
static const_int scalar = 4;
inline int first(void) { return values[0]; }
inline int second(void) { return scalar; }
int caller(void) { return first() + second(); }
