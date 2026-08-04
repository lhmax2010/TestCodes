# x86_64 port of run_r7_t16c_linker_warnings.sh 内嵌 ARM start.S
# 语义：r4=call_main(1)；r0=call_archive(1)；exit((r0+r4)==4 ? 0 : 1)。
# ARM r4（callee-saved）对应 %ebx（callee-saved），跨第二次调用保存。
.text
.global _start
.type _start,@function
_start:
  mov $1, %edi
  call call_main
  mov %eax, %ebx
  mov $1, %edi
  call call_archive
  add %ebx, %eax
  cmp $4, %eax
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
