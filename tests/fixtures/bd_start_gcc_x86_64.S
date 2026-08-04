# x86_64 port of r7-baseline-differences/cases/start_gcc.S
# ARM 原语义：call(1)==11 则 exit(0)，否则 exit(1)。
# （gcc 格 f 退出为外部符号，绑定 provider f：1+10=11，与目标无关。）
.text
.global _start
.type _start,@function
_start:
  mov $1, %edi
  call call
  cmp $11, %eax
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
