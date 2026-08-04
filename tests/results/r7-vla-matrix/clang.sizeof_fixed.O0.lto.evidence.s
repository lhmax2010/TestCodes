	.file	"sizeof_fixed.c"
	.text
	.globl	metadata                        # -- Begin function metadata
	.p2align	4
	.type	metadata,@function
metadata:                               # @metadata
	.cfi_startproc
# %bb.0:                                # %entry
	pushq	%rbp
	.cfi_def_cfa_offset 16
	.cfi_offset %rbp, -16
	movq	%rsp, %rbp
	.cfi_def_cfa_register %rbp
	movl	$8, %eax
	popq	%rbp
	.cfi_def_cfa %rsp, 8
	retq
.Lfunc_end0:
	.size	metadata, .Lfunc_end0-metadata
	.cfi_endproc
                                        # -- End function
	.globl	probe                           # -- Begin function probe
	.p2align	4
	.type	probe,@function
probe:                                  # @probe
	.cfi_startproc
# %bb.0:                                # %entry
	pushq	%rbp
	.cfi_def_cfa_offset 16
	.cfi_offset %rbp, -16
	movq	%rsp, %rbp
	.cfi_def_cfa_register %rbp
	subq	$16, %rsp
	callq	metadata
	movl	%eax, -4(%rbp)                  # 4-byte Spill
	movl	$1, %edi
	callq	f.c99if
	movl	%eax, %ecx
	movl	-4(%rbp), %eax                  # 4-byte Reload
	addl	%ecx, %eax
	addq	$16, %rsp
	popq	%rbp
	.cfi_def_cfa %rsp, 8
	retq
.Lfunc_end1:
	.size	probe, .Lfunc_end1-probe
	.cfi_endproc
                                        # -- End function
	.section	.text.f.c99if,"axG",@progbits,f.c99if,comdat
	.hidden	f.c99if                         # -- Begin function f.c99if
	.weak	f.c99if
	.p2align	4
	.type	f.c99if,@function
f.c99if:                                # @f.c99if
	.cfi_startproc
# %bb.0:                                # %entry
	pushq	%rbp
	.cfi_def_cfa_offset 16
	.cfi_offset %rbp, -16
	movq	%rsp, %rbp
	.cfi_def_cfa_register %rbp
	movl	%edi, -4(%rbp)
	movl	-4(%rbp), %eax
	addl	$1, %eax
	popq	%rbp
	.cfi_def_cfa %rsp, 8
	retq
.Lfunc_end2:
	.size	f.c99if, .Lfunc_end2-f.c99if
	.cfi_endproc
                                        # -- End function
	.ident	"clang version 21.1.1 (git://review.tizen.org/git/platform/upstream/llvm 157ff194b1acebec5a9ca7bb3af66c3c45d11847)"
	.section	".note.GNU-stack","",@progbits
	.addrsig
	.addrsig_sym metadata
	.addrsig_sym f.c99if
