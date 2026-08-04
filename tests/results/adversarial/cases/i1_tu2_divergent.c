inline int f(int x) { return x + 2; }   /* divergent body：LTO prevailing 任选 */
int g2(int x) { return f(x) * 2; }
