/* sizeof(&f)：& 处于不求值语境 → 不退出，应改写 */
inline int f(int x) { return x + 1; }
int g(int x) { return (int)sizeof(&f) + f(x); }
