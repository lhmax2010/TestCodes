# x86_64 port of r7-vla-matrix/cases/start_sizeof_fixed.S
# ARM 原语义：probe()==6 则 exit(0)，否则 exit(1)。
# 映射变更：6 = sizeof(&f)(ARM 4) + f.c99if(1)=2；x86_64 指针 8 字节，
# 故期望值改为 10 = sizeof(&f)(8) + 2。
.text
.global _start
.type _start,@function
_start:
  call probe
  cmp $10, %eax
  je .Lpass
  mov $1, %edi
  jmp .Lexit
.Lpass:
  xor %edi, %edi
.Lexit:
  mov $60, %eax        # SYS_exit
  syscall
.size _start, .-_start
.section .note.GNU-stack,"",@progbits
