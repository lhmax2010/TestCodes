extern int call_a(void);
extern int call_b(void);
void _start(void) {
  int code = call_a() * 10 + call_b();
  __asm__ volatile("mov $60, %%eax\n\tsyscall" :: "D"(code) : "rax", "rcx", "r11", "memory");
  __builtin_unreachable();
}
