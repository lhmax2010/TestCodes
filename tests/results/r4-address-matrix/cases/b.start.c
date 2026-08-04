extern int f(void);
extern int call_r5(void);
extern int call_r3(void);
extern void *addr_r3(void);
void _start(void) {
  int code = 0;
  if (call_r5() == 11) code |= 1;
  if (call_r3() == 22) code |= 2;
  if (addr_r3() == (void *)&f) code |= 4;
  __asm__ volatile("mov $60, %%eax\n\tsyscall" :: "D"(code) : "rax", "rcx", "r11", "memory");
  __builtin_unreachable();
}
