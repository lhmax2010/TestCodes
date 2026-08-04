extern int call_a(void);
extern void *addr_b(void);
void _start(void) {
  int code = call_a() + (addr_b() != 0);
  __asm__ volatile("mov $60, %%eax\n\tsyscall" :: "D"(code) : "rax", "rcx", "r11", "memory");
  __builtin_unreachable();
}
