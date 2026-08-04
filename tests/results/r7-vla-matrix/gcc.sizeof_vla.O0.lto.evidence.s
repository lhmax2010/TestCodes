	.file	"sizeof_vla.c"
	.text
	.globl	probe
	.type	probe, @function
probe:
.LFB1:
	.cfi_startproc
	pushq	%rbp
	.cfi_def_cfa_offset 16
	.cfi_offset 6, -16
	movq	%rsp, %rbp
	.cfi_def_cfa_register 6
	subq	$16, %rsp
	movl	$f, %edi
	call	consume
	sall	$2, %eax
	movl	%eax, -4(%rbp)
	movl	$1, %edi
	call	f
	movl	-4(%rbp), %edx
	addl	%edx, %eax
	leave
	.cfi_def_cfa 7, 8
	ret
	.cfi_endproc
.LFE1:
	.size	probe, .-probe
	.ident	"GCC: (GNU) 14.2.0"
	.section	.note.GNU-stack,"",@progbits
