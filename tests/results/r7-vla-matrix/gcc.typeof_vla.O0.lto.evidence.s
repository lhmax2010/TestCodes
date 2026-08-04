	.file	"typeof_vla.c"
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
	pushq	%r12
	pushq	%rbx
	subq	$16, %rsp
	.cfi_offset 12, -24
	.cfi_offset 3, -32
	movq	%rsp, %rax
	movq	%rax, %r12
	movl	$f, %edi
	call	consume
	movl	%eax, %ecx
	movslq	%ecx, %rax
	subq	$1, %rax
	movq	%rax, -24(%rbp)
	movslq	%ecx, %rax
	leaq	0(,%rax,4), %rdx
	movl	$16, %eax
	subq	$1, %rax
	addq	%rdx, %rax
	movl	$16, %esi
	movl	$0, %edx
	divq	%rsi
	imulq	$16, %rax, %rax
	subq	%rax, %rsp
	movq	%rsp, %rax
	addq	$3, %rax
	shrq	$2, %rax
	salq	$2, %rax
	movq	%rax, -32(%rbp)
	movl	%ecx, %eax
	leal	0(,%rax,4), %ebx
	movl	$1, %edi
	call	f
	addl	%ebx, %eax
	movq	%r12, %rsp
	leaq	-16(%rbp), %rsp
	popq	%rbx
	popq	%r12
	popq	%rbp
	.cfi_def_cfa 7, 8
	ret
	.cfi_endproc
.LFE1:
	.size	probe, .-probe
	.ident	"GCC: (GNU) 14.2.0"
	.section	.note.GNU-stack,"",@progbits
