/* 候选自身 asm label "h" 改名后撞上既有 "h.c99if"：碰撞检查须作用于改名后名字 */
int other(void) __asm__("h.c99if");
int other(void) { return 9; }
inline int f(int x) __asm__("h");
inline int f(int x) { return x + 1; }
int g(int x) { return f(x) + other(); }
