	.file	"gnu_inline_fortify.c"
	.text
	.globl	fortified_copy_and_format       # -- Begin function fortified_copy_and_format
	.p2align	4
	.type	fortified_copy_and_format,@function
fortified_copy_and_format:              # @fortified_copy_and_format
	.cfi_startproc
# %bb.0:                                # %entry
	pushq	%r15
	.cfi_def_cfa_offset 16
	pushq	%r14
	.cfi_def_cfa_offset 24
	pushq	%rbx
	.cfi_def_cfa_offset 32
	subq	$64, %rsp
	.cfi_def_cfa_offset 96
	.cfi_offset %rbx, -32
	.cfi_offset %r14, -24
	.cfi_offset %r15, -16
	movq	%rdi, %rbx
	cmpq	$63, %rdx
	movl	$63, %r14d
	cmovbq	%rdx, %r14
	movq	%rsp, %r15
	movl	$64, %ecx
	movq	%r15, %rdi
	movq	%r14, %rdx
	callq	__memcpy_chk@PLT
	movb	$0, (%rsp,%r14)
	leaq	.L.str(%rip), %rcx
	movq	%rbx, %rdi
	movl	$1, %esi
	movq	$-1, %rdx
	movq	%r15, %r8
	xorl	%eax, %eax
	callq	__sprintf_chk@PLT
	addq	$64, %rsp
	.cfi_def_cfa_offset 32
	popq	%rbx
	.cfi_def_cfa_offset 24
	popq	%r14
	.cfi_def_cfa_offset 16
	popq	%r15
	.cfi_def_cfa_offset 8
	retq
.Lfunc_end0:
	.size	fortified_copy_and_format, .Lfunc_end0-fortified_copy_and_format
	.cfi_endproc
                                        # -- End function
	.type	.L.str,@object                  # @.str
	.section	.rodata.str1.1,"aMS",@progbits,1
.L.str:
	.asciz	"%s"
	.size	.L.str, 3

	.ident	"clang version 21.1.1 (git://review.tizen.org/git/platform/upstream/llvm 157ff194b1acebec5a9ca7bb3af66c3c45d11847)"
	.section	".note.GNU-stack","",@progbits
	.addrsig
