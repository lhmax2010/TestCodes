extern int g1(int);
extern int g2(int);
int main(void) { return (g1(10) == 11 && g2(10) == 22) ? 0 : 1; }
