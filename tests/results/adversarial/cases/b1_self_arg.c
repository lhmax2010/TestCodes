/* f((void*)f)：同一调用内被调位=直呼、参数位=取址 → 双侧应退出(R7 Use 粒度修复回归靶) */
inline int f(const void *p) { return p != 0; }
int g(void) { return f((const void *)f); }
