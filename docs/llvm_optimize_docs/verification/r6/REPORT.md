# Codex verification report R6

Date: 2026-07-22

## Verdict

R6 is complete. The GCC VLA/VM regression is fixed, all requested task 2-5
assertions pass, the R5 resident regression set has no new failure, and the
GBS source/offline dependency operation package is ready for privileged RPM
builds on the development host.

## Task 1: GCC VM-aware reference accounting

The R5 blanket `in_sizeof`/`in_typeof` skip was replaced with delayed
accounting in `gcc/c/c-typeck.cc`:

1. A function reference or direct call seen while `in_sizeof` or `in_typeof`
   is active is saved on a parser-obstack stack with its nesting level.
2. GCC completes semantic construction of the operand type.
3. The existing `pop_maybe_used(bool used)` point commits or discards the
   pending fallback references. Nested contexts move committed entries to the
   enclosing level; the outermost VM context updates the normal reference and
   direct-call counters used by R9.

The selected predicates are GCC's existing C frontend decisions at the exact
points where the complete operand type is available:

- `C_TYPE_VARIABLE_SIZE(TREE_TYPE(folded_expr))` for expression `sizeof`.
- `C_TYPE_VARIABLE_SIZE(type)` for type-name `sizeof`.
- `c_type_variably_modified_p(ret.spec)` / the saved `was_vm` value for
  `typeof` type and expression parsing.

This is deliberately later than identifier lookup. `c_vla_type_p` on the
immediate referenced declaration would be too early and too narrow: the VM
property belongs to the completed `sizeof`/`typeof` operand type and can be
introduced by a derived type. Reusing GCC's pre-existing VM decision also
keeps fallback accounting aligned with whether C semantics evaluate the
operand.

The GCC R5-to-R6 incremental diff is
`patches/gcc-c99-inline-fallback-r5-to-r6.patch`; it changes only
`gcc/c/c-typeck.cc`. `git diff --check` passes.

## Companion Clang finalization correction

The new annotate finalization assertion exposed that
`llvm.global.annotations` was not classified as a retention-only use. The R6
Clang delta adds it alongside `llvm.used`/`llvm.compiler.used`, ignores such
retention users while scanning, and still requires at least one real direct
call before an in-place Release-finalization rename. This preserves the R5
mechanism and prevents metadata from retaining or resurrecting the original
name.

The Clang R5-to-R6 incremental diff is
`patches/clang-c99-inline-fallback-r5-to-r6.patch`; it changes only
`clang/lib/CodeGen/CodeGenModule.cpp`. `git diff --check` passes.

## Assertion results

| Area | Result |
|---|---:|
| VLA/fixed-size GCC+Clang, O0/O2/Os, non-LTO/LTO | 48/48 pass |
| `_Generic`/conditional and unevaluated regression cells | 16/16 pass |
| Frozen GCC/Clang baseline-difference record cells | 4/4 pass |
| Release finalization, annotate, and coverage cells | 12/12 pass |
| T16c mixed-link bfd/LLD negative diagnostics | 4/4 pass |
| R5/R4 resident regression suites | 10/10 classified pass |

Full row-level tables and evidence locations are in `ASSERTION_TABLES.md`.
The matrix evidence includes symbol tables, assembly/disassembly or
relocations, and QEMU runtime output; no result relies on source inspection
alone.

## GBS RPM preparation

Base commits:

- GCC: `c7b009d4bfb62e6d798f6c37165765668bf5a10c`
- LLVM: `c30fc2d9dfbf6d5c97bfd3255007cb3b31967c21`

Nonprivileged exports completed successfully with the requested configs:

- `gbs.conf` + `gcc-armv7l.spec`, host `-A x86_64`.
- `gbs.conf` + `gcc-aarch64.spec`, host `-A x86_64`.
- `gbs_llvm.conf` + `llvm.spec`, host `-A x86_64`.

Command/status summaries are retained in
`logs/gbs-gcc-armv7l-export-only.log`,
`logs/gbs-gcc-aarch64-export-only.log`, and
`logs/gbs-llvm-export-only.log`.

The exported GCC source patch matches the delivered full patch for both
target specs; the exported Clang patch also matches byte-for-byte. Selective
source extraction followed by `patch --dry-run -p1` passes for all 5 GCC and
6 Clang modified files.

`operation-package/r6-offline-dependencies-x86_64.tar` is approximately
1.2 GB and contains 110 GCC-cache RPMs plus 118 LLVM-cache RPMs and their
repository metadata. The GCC set includes the separately verified aarch64
requirement `binutils-aarch64-2.43-2.1.x86_64.rpm` with repository SHA-256
`7249e4a7368fbbffecbc9b0ff47be8cbb639de97e610f3adfb3225f1c7e99a63`.

The complete privileged development-host sequence is documented in
`operation-package/README.md` and executable as
`operation-package/run-manual-gbs-build.sh`. No privileged build step was
executed here, as required.

Key payload hashes:

| File | SHA-256 |
|---|---|
| GCC R6 full patch | `a3c0affb0ec6283aeccd8fb50c78d583ea85b9ff5168251a5155dd489b557b34` |
| GCC R5-to-R6 incremental patch | `d63e70fe8fcf11a1304769178f11149a191c4a2ea97baff3163c2d39a4a1a230` |
| Clang R6 full patch | `670e0153a834df628505d61b800e4f72929f677fbaf159fd92db43c7379330bd` |
| Clang R5-to-R6 incremental patch | `99a7869444040a58d071dc679a310d7f75dde6df081ac0bdad840eb9f7bde77c` |
| GCC armv7l source archive | `7ce8af89a3f60dc11613f0f0a31c75b1b2b766fcb5a43176bc2ca06eb6118919` |
| GCC aarch64 source archive | `606aa21be87d1b1bb7decf82ef54092fc7401361dc3148d293077668dec91ffa` |
| LLVM source archive | `1177675012c2336fff908f8918988e2e7da4c29a1fe2bf5f4da83a781420c369` |
| Offline dependency archive | `6d0a7ac1ead27e6da9cbba86b06537bc39963daad0e5b08403641fc6445b2dec` |

The two GCC source archives are separate native GBS exports and have
different archive timestamps; both contain the same byte-identical R6 full
patch and each is independently covered by the payload manifest.

## GBS worktree compatibility finding

GBS 2.0.6's `/usr/bin/depanneur` discovers Git packages only when `.git` is a
directory. A Git worktree has a `.git` pointer file and therefore produces
`No source package found`, although direct `gbs export` succeeds. All final
exports used independent local clones, and the delivered build script does
the same. This explains the initial export-only false start and avoids it on
the development host.

## Isolation

The primary GCC tree was not modified. The primary LLVM tree's pre-existing
packaging changes were not modified or reverted. All source edits, package
spec wiring, builds, matrices, and exports live under this R6 result
directory.
