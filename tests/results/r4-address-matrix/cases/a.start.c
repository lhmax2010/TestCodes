extern int f(void);
extern int call_r5(void);
extern int call_r3(void);
extern void *addr_r5(void);
extern void *addr_r3(void);
void _start(void) {
  int code = 0;
  if (call_r5() == 22) code |= 1;
  if (addr_r5() == addr_r3()) code |= 2;
  if (addr_r5() == (void *)&f) code |= 4;
  if (call_r3() == 22) code |= 8;
  __asm__ volatile("mov $60, %%eax\n\tsyscall" :: "D"(code) : "rax", "rcx", "r11", "memory");
  __builtin_unreachable();
}
