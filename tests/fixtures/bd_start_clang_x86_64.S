# x86_64 port of r7-baseline-differences/cases/start_clang.S
# ARM 原语义：call(1)==2 则 exit(0)，否则 exit(1)。
# （clang 格 f 重写为 f.c99if 本地绑定：1+1=2，与目标无关。）
.text
.global _start
.type _start,@function
_start:
  mov $1, %edi
  call call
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
