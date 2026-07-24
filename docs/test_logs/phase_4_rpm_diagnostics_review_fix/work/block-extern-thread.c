extern _Thread_local int state;
inline int f(void) { extern _Thread_local int state; return state; }
int caller(void) { return f(); }
