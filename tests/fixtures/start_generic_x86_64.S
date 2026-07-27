# x86_64 port of start_generic.S
# 语义：g()==1 且 provider_address()==saved 则 exit(0)，否则 exit(1)。
.text
.global _start
.type _start,@function
_start:
  call g
  cmp $1, %eax
  jne .Lfail
  call provider_address
  mov saved(%rip), %rcx
  cmp %rcx, %rax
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
