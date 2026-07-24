extern int probe(void);
int main(void) { return !(probe() == (int)sizeof(void *) + 2); }
