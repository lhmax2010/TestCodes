/* constructor + 初始化器取址：原因集合规范序 constructor 在 address-taken 前 */
inline void f(void) __attribute__((constructor));
inline void f(void) {}
void (*saved)(void) = f;
void g(void) { f(); }
