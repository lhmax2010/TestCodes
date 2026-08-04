# x86_64 port of r7-vla-matrix/cases/start_vla.S
# ARM 原语义：probe()==23 且 identity()==1 则 exit(0)，否则 exit(1)。
# （23 = sizeof(int[3])=12 + provider f(1)=11；int 在 x86_64 同为 4 字节，数值不变。）
.text
.global _start
.type _start,@function
_start:
  call probe
  cmp $23, %eax
  jne .Lfail
  call identity
  cmp $1, %eax
  jne .Lfail
  xor %edi, %edi
  jmp .Lexit
.Lfail:
  mov $1, %edi
.Lexit:
  mov $60, %eax        # SYS_exit
  syscall
.size _start, .-_start
.section .note.GNU-stack,"",@progbits
