	.file	"typeof_vla.c"
	.text
	.p2align 4
	.globl	probe
	.type	probe, @function
probe:
.LFB1:
	.cfi_startproc
	pushq	%rbx
	.cfi_def_cfa_offset 16
	.cfi_offset 3, -16
	movl	$f, %edi
	call	consume
	movl	$1, %edi
	movl	%eax, %ebx
	call	f
	leal	(%rax,%rbx,4), %eax
	popq	%rbx
	.cfi_def_cfa_offset 8
	ret
	.cfi_endproc
.LFE1:
	.size	probe, .-probe
	.ident	"GCC: (GNU) 14.2.0"
	.section	.note.GNU-stack,"",@progbits
