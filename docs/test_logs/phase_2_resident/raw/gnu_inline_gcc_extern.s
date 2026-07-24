	.file	"gnu_inline_extern.c"
	.text
	.p2align 4
	.globl	call
	.type	call, @function
call:
.LFB1:
	.cfi_startproc
	leal	1(%rdi), %eax
	ret
	.cfi_endproc
.LFE1:
	.size	call, .-call
	.ident	"GCC: (GNU) 14.2.0"
	.section	.note.GNU-stack,"",@progbits
