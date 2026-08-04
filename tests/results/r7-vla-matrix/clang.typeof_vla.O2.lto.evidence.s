	.file	"typeof_vla.c"
	.text
	.globl	probe                           # -- Begin function probe
	.p2align	4
	.type	probe,@function
probe:                                  # @probe
	.cfi_startproc
# %bb.0:                                # %entry
	pushq	%rbx
	.cfi_def_cfa_offset 16
	.cfi_offset %rbx, -16
	movq	f@GOTPCREL(%rip), %rdi
	callq	consume@PLT
	movl	%eax, %ebx
	movl	$1, %edi
	callq	f@PLT
                                        # kill: def $eax killed $eax def $rax
	leal	(%rax,%rbx,4), %eax
	popq	%rbx
	.cfi_def_cfa_offset 8
	retq
.Lfunc_end0:
	.size	probe, .Lfunc_end0-probe
	.cfi_endproc
                                        # -- End function
	.ident	"clang version 21.1.1 (git://review.tizen.org/git/platform/upstream/llvm 157ff194b1acebec5a9ca7bb3af66c3c45d11847)"
	.section	".note.GNU-stack","",@progbits
	.addrsig
	.addrsig_sym f
