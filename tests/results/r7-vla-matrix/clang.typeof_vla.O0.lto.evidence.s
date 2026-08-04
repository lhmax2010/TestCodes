	.file	"typeof_vla.c"
	.text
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
	subq	$32, %rsp
	movq	f@GOTPCREL(%rip), %rdi
	callq	consume@PLT
	movl	%eax, %eax
                                        # kill: def $rax killed $eax
	movq	%rsp, %rcx
	movq	%rcx, -8(%rbp)
	movq	%rax, -16(%rbp)
	shlq	$2, %rax
	movq	%rax, -24(%rbp)                 # 8-byte Spill
	movl	$1, %edi
	callq	f@PLT
	movl	%eax, %ecx
	movq	-24(%rbp), %rax                 # 8-byte Reload
	movslq	%ecx, %rcx
	addq	%rcx, %rax
                                        # kill: def $eax killed $eax killed $rax
	movq	-8(%rbp), %rcx
	movq	%rcx, %rsp
	movq	%rbp, %rsp
	popq	%rbp
	.cfi_def_cfa %rsp, 8
	retq
.Lfunc_end0:
	.size	probe, .Lfunc_end0-probe
	.cfi_endproc
                                        # -- End function
	.ident	"clang version 21.1.1 (git://review.tizen.org/git/platform/upstream/llvm 157ff194b1acebec5a9ca7bb3af66c3c45d11847)"
	.section	".note.GNU-stack","",@progbits
	.addrsig
	.addrsig_sym consume
	.addrsig_sym f
