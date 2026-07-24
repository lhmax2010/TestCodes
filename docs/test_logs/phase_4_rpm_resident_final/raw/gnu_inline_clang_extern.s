	.file	"gnu_inline_extern.c"
	.text
	.globl	call                            # -- Begin function call
	.p2align	4
	.type	call,@function
call:                                   # @call
	.cfi_startproc
# %bb.0:
                                        # kill: def $edi killed $edi def $rdi
	leal	1(%rdi), %eax
	retq
.Lfunc_end0:
	.size	call, .Lfunc_end0-call
	.cfi_endproc
                                        # -- End function
	.ident	"clang version 21.1.1"
	.section	".note.GNU-stack","",@progbits
	.addrsig
