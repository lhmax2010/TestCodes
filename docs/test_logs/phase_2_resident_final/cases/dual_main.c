inline int f(void) { return 3; }
extern int from_archive(void);
int main(void) { return !(f() + from_archive() == 6); }
