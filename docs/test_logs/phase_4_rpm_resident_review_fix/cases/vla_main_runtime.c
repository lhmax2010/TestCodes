extern int probe(void), identity(void);
int main(void) { return !(probe() == 23 && identity()); }
