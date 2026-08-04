	.file	"typeof_fixed.c"
	.text
	.globl	probe                           # -- Begin function probe
	.p2align	4
	.type	probe,@function
probe:                                  # @probe
	.cfi_startproc
# %bb.0:                                # %entry
	movl	$1, %edi
	jmp	f.c99if                         # TAILCALL
.Lfunc_end0:
	.size	probe, .Lfunc_end0-probe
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
                                        # kill: def $edi killed $edi def $rdi
	leal	1(%rdi), %eax
	retq
.Lfunc_end1:
	.size	f.c99if, .Lfunc_end1-f.c99if
	.cfi_endproc
                                        # -- End function
	.type	typed_function,@object          # @typed_function
	.data
	.globl	typed_function
	.p2align	3, 0x0
typed_function:
	.quad	1
	.size	typed_function, 8

	.ident	"clang version 21.1.1 (git://review.tizen.org/git/platform/upstream/llvm 157ff194b1acebec5a9ca7bb3af66c3c45d11847)"
	.section	".note.GNU-stack","",@progbits
	.addrsig
