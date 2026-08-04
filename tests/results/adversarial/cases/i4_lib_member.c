/* 归档成员：自带 f.c99if + 一个无关强符号 trigger（主 TU 因 trigger 拉入本成员） */
inline int f(int x) { return x + 1; }
int trigger(void) { return 42; }
int lib_use(int x) { return f(x) + 1; }
