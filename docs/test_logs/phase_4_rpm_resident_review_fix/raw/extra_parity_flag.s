	.file	"extra_parity.c"
	.text
	.globl	g                               # -- Begin function g
	.p2align	4
	.type	g,@function
g:                                      # @g
	.cfi_startproc
# %bb.0:
                                        # kill: def $edi killed $edi def $rdi
	leal	(%rdi,%rdi,2), %eax
	incl	%eax
	retq
.Lfunc_end0:
	.size	g, .Lfunc_end0-g
	.cfi_endproc
                                        # -- End function
	.ident	"clang version 21.1.1"
	.section	".note.GNU-stack","",@progbits
	.addrsig
