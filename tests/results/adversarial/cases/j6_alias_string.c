/* alias("f") 汇编名级引用：基线与兜底后均应响亮失败、行为不变 */
inline int f(int x) { return x + 1; }
int galias(int x) __attribute__((alias("f")));
int g(int x) { return galias(x); }
