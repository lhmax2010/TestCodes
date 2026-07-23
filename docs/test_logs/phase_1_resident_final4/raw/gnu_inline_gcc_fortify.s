	.file	"gnu_inline_fortify.c"
	.text
	.section	.rodata.str1.1,"aMS",@progbits,1
.LC0:
	.string	"%s"
	.text
	.p2align 4
	.globl	fortified_copy_and_format
	.type	fortified_copy_and_format, @function
fortified_copy_and_format:
.LFB37:
	.cfi_startproc
	movl	$63, %eax
	subq	$72, %rsp
	.cfi_def_cfa_offset 80
	movq	%rdi, %r8
	movq	%rsi, %rcx
	cmpq	%rax, %rdx
	movq	%rsp, %rdi
	cmovbe	%rdx, %rax
	movq	%rsp, %rdx
	cmpl	$8, %eax
	jnb	.L21
.L2:
	xorl	%esi, %esi
	testb	$4, %al
	jne	.L22
	testb	$2, %al
	jne	.L23
.L6:
	testb	$1, %al
	jne	.L24
.L7:
	movb	$0, (%rsp,%rax)
	movl	$.LC0, %esi
	movq	%r8, %rdi
	xorl	%eax, %eax
	call	sprintf
	addq	$72, %rsp
	.cfi_remember_state
	.cfi_def_cfa_offset 8
	ret
	.p2align 4,,10
	.p2align 3
.L24:
	.cfi_restore_state
	movzbl	(%rcx,%rsi), %ecx
	movb	%cl, (%rdi,%rsi)
	jmp	.L7
	.p2align 4,,10
	.p2align 3
.L23:
	movzwl	(%rcx,%rsi), %r9d
	movw	%r9w, (%rdi,%rsi)
	addq	$2, %rsi
	testb	$1, %al
	je	.L7
	jmp	.L24
	.p2align 4,,10
	.p2align 3
.L22:
	movl	(%rcx), %esi
	movl	%esi, (%rdi)
	movl	$4, %esi
	testb	$2, %al
	je	.L6
	jmp	.L23
	.p2align 4,,10
	.p2align 3
.L21:
	movl	%eax, %r9d
	xorl	%ecx, %ecx
	andl	$-8, %r9d
.L3:
	movl	%ecx, %edi
	addl	$8, %ecx
	movq	(%rsi,%rdi), %r10
	movq	%r10, (%rdx,%rdi)
	cmpl	%r9d, %ecx
	jb	.L3
	leaq	(%rdx,%rcx), %rdi
	addq	%rsi, %rcx
	jmp	.L2
	.cfi_endproc
.LFE37:
	.size	fortified_copy_and_format, .-fortified_copy_and_format
	.ident	"GCC: (GNU) 14.2.0"
	.section	.note.GNU-stack,"",@progbits
