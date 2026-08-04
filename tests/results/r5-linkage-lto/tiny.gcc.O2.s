	.file	"tiny.c"
	.text
	.p2align 4
	.globl	call_tiny
	.type	call_tiny, @function
call_tiny:
.LFB1:
	.cfi_startproc
	leal	1(%rdi), %eax
	ret
	.cfi_endproc
.LFE1:
	.size	call_tiny, .-call_tiny
	.ident	"GCC: (GNU) 14.2.0"
	.section	.note.GNU-stack,"",@progbits
