	.file	"typeof_fixed.c"
	.text
	.section	.text.f.c99if,"axG",@progbits,f.c99if,comdat
	.weak	f.c99if
	.hidden	f.c99if
	.type	f.c99if, @function
f.c99if:
.LFB0:
	.cfi_startproc
	pushq	%rbp
	.cfi_def_cfa_offset 16
	.cfi_offset 6, -16
	movq	%rsp, %rbp
	.cfi_def_cfa_register 6
	movl	%edi, -4(%rbp)
	movl	-4(%rbp), %eax
	addl	$1, %eax
	popq	%rbp
	.cfi_def_cfa 7, 8
	ret
	.cfi_endproc
.LFE0:
	.size	f.c99if, .-f.c99if
	.globl	typed_function
	.data
	.align 8
	.type	typed_function, @object
	.size	typed_function, 8
typed_function:
	.quad	1
	.text
	.globl	probe
	.type	probe, @function
probe:
.LFB1:
	.cfi_startproc
	pushq	%rbp
	.cfi_def_cfa_offset 16
	.cfi_offset 6, -16
	movq	%rsp, %rbp
	.cfi_def_cfa_register 6
	movl	$1, %edi
	call	f.c99if
	popq	%rbp
	.cfi_def_cfa 7, 8
	ret
	.cfi_endproc
.LFE1:
	.size	probe, .-probe
	.ident	"GCC: (GNU) 14.2.0"
	.section	.note.GNU-stack,"",@progbits
