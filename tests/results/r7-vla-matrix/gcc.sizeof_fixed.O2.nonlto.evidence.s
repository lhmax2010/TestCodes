	.file	"sizeof_fixed.c"
	.text
	.section	.text.f.c99if,"axG",@progbits,f.c99if,comdat
	.p2align 4
	.weak	f.c99if
	.hidden	f.c99if
	.type	f.c99if, @function
f.c99if:
.LFB0:
	.cfi_startproc
	leal	1(%rdi), %eax
	ret
	.cfi_endproc
.LFE0:
	.size	f.c99if, .-f.c99if
	.text
	.p2align 4
	.globl	metadata
	.type	metadata, @function
metadata:
.LFB1:
	.cfi_startproc
	movl	$8, %eax
	ret
	.cfi_endproc
.LFE1:
	.size	metadata, .-metadata
	.p2align 4
	.globl	probe
	.type	probe, @function
probe:
.LFB2:
	.cfi_startproc
	subq	$8, %rsp
	.cfi_def_cfa_offset 16
	movl	$1, %edi
	call	f.c99if
	addq	$8, %rsp
	.cfi_def_cfa_offset 8
	addl	$8, %eax
	ret
	.cfi_endproc
.LFE2:
	.size	probe, .-probe
	.ident	"GCC: (GNU) 14.2.0"
	.section	.note.GNU-stack,"",@progbits
