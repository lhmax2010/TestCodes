/* f 被退出(取址)时不改名 → 与既有 f.c99if 符号无碰撞检查义务，应编译通过 */
int collision(void) __asm__("f.c99if");
int collision(void) { return 2; }
inline int f(void) { return 1; }
void *take(void) { return (void *)&f; }
int g(void) { return f() + collision(); }
