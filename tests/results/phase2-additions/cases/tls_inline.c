static _Thread_local int t;
inline int f(void) { return t; }
int g(void) { return f(); }
