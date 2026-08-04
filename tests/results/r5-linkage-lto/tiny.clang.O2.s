	.file	"tiny.c"
	.text
	.globl	call_tiny                       # -- Begin function call_tiny
	.p2align	4
	.type	call_tiny,@function
call_tiny:                              # @call_tiny
	.cfi_startproc
# %bb.0:                                # %entry
                                        # kill: def $edi killed $edi def $rdi
	leal	1(%rdi), %eax
	retq
.Lfunc_end0:
	.size	call_tiny, .Lfunc_end0-call_tiny
	.cfi_endproc
                                        # -- End function
	.ident	"clang version 21.1.1 (git://review.tizen.org/git/platform/upstream/llvm 157ff194b1acebec5a9ca7bb3af66c3c45d11847)"
	.section	".note.GNU-stack","",@progbits
	.addrsig
