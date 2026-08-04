	.file	"typeof_fixed.c"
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
	.globl	probe
	.type	probe, @function
probe:
.LFB1:
	.cfi_startproc
	movl	$1, %edi
	jmp	f.c99if
	.cfi_endproc
.LFE1:
	.size	probe, .-probe
	.globl	typed_function
	.data
	.align 8
	.type	typed_function, @object
	.size	typed_function, 8
typed_function:
	.quad	1
	.ident	"GCC: (GNU) 14.2.0"
	.section	.note.GNU-stack,"",@progbits
