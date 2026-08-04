# x86_64 port of r7-vla-matrix/cases/start_typeof_fixed.S
# ARM 原语义：probe()==2 则 exit(0)，否则 exit(1)。（2 = f.c99if(1)，与目标无关。）
.text
.global _start
.type _start,@function
_start:
  call probe
  cmp $2, %eax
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
