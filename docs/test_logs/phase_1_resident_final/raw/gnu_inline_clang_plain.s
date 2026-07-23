	.file	"gnu_inline_plain.c"
	.text
	.globl	f                               # -- Begin function f
	.p2align	4
	.type	f,@function
f:                                      # @f
	.cfi_startproc
# %bb.0:                                # %entry
                                        # kill: def $edi killed $edi def $rdi
	leal	1(%rdi), %eax
	retq
.Lfunc_end0:
	.size	f, .Lfunc_end0-f
	.cfi_endproc
                                        # -- End function
	.globl	call                            # -- Begin function call
	.p2align	4
	.type	call,@function
call:                                   # @call
	.cfi_startproc
# %bb.0:                                # %entry
                                        # kill: def $edi killed $edi def $rdi
	leal	1(%rdi), %eax
	retq
.Lfunc_end1:
	.size	call, .Lfunc_end1-call
	.cfi_endproc
                                        # -- End function
	.ident	"clang version 21.1.1 (git://review.tizen.org/git/platform/upstream/llvm 157ff194b1acebec5a9ca7bb3af66c3c45d11847)"
	.section	".note.GNU-stack","",@progbits
	.addrsig
