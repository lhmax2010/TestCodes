# x86_64 port of start_direct.S (ARM original: bl g; cmp r0,#7; exit(r0==7?0:1))
# 语义：调用 g()，返回值==7 则 exit(0)，否则 exit(1)。
.text
.global _start
.type _start,@function
_start:
  call g
  cmp $7, %eax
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
