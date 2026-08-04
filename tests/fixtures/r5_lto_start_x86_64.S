# x86_64 port of start.S（ARM 原版见冻结 runner run_r5_linkage_lto.sh 内联 heredoc：
#   bl a; mov r4,r0; bl b; cmp r4,r0; bne fail; cmp r0,#11 / #22; svc exit）
# 语义：a()==b() 且共同返回值 ∈ {11,22} 则 exit(0)，否则 exit(1)。
# %ebx 对应 ARM r4（同为被调用者保存寄存器，可跨 call 保持 a() 的结果）。
.text
.global _start
.type _start,@function
_start:
  call a
  mov %eax, %ebx
  call b
  cmp %ebx, %eax
  jne .Lfail
  cmp $11, %eax
  je .Lok
  cmp $22, %eax
  je .Lok
.Lfail:
  mov $1, %edi
  jmp .Lexit
.Lok:
  xor %edi, %edi
.Lexit:
  mov $60, %eax        # SYS_exit（ARM 原版为 r7=1 + svc #0）
  syscall
.size _start, .-_start
.section .note.GNU-stack,"",@progbits
