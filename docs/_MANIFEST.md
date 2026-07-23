# Dependency Bundle Manifest

Date: 2026-07-23

## Layout

```text
docs/
|-- README.md
|-- PACKAGING_REPORT.md
|-- _MANIFEST.md
|-- FILELIST.txt
|-- SHA256SUMS.txt
|-- design.md
|-- benchmark-full-autonomy-prompt.md
|-- design_changes/
|   |-- design-change-1-r7-baseline.md
|   `-- change-1-apply-pack.md
`-- llvm_optimize_docs/
    |-- c99-inline-fallback-spec-v1.6-final-r7.md
    |-- c99-inline-fallback-spec-v1.6-final.md
    |-- m1-workorder-v2.md
    |-- final-gate-arbitration-v1.5.md
    |-- freeze-scan-log.txt
    |-- patches/
    |-- verification/
    |   |-- CASES_INDEX.md
    |   |-- r4/
    |   |-- r5/
    |   |-- r6/
    |   |-- r7/
    |   `-- r7b/
    `-- operation-package/
```

`FILELIST.txt` is the complete per-regular-file role inventory. Roles are
classified by package group. `SHA256SUMS.txt` covers all regular files except
the checksum file itself.

## Role Map

| Path | Role |
|---|---|
| `design.md`, `benchmark-full-autonomy-prompt.md`, `design_changes/` | Group 7 frozen benchmark/docs suite |
| `llvm_optimize_docs/c99-inline-fallback-spec-*`, `m1-workorder-v2.md` | Group 1 normative design attachments |
| `llvm_optimize_docs/final-gate-arbitration-v1.5.md`, `freeze-scan-log.txt` | Group 2 evidence chain |
| `llvm_optimize_docs/patches/` | Group 3 implementation history and current R7b baseline |
| `llvm_optimize_docs/verification/` | Group 4 reports, assertion tables, runners, fixtures, and captured evidence |
| `llvm_optimize_docs/operation-package/` | Group 5 R6 GBS operation package and offline dependency closure |
| Root metadata files | Group 6 package description, inventory, and integrity data |

The unsuffixed specification is a byte-identical compatibility copy of the
current R7 specification. No superseded R6 specification text is included as a
design authority.

## Group 7 Fingerprint Evidence

Command:

```sh
sha256sum design.md benchmark-full-autonomy-prompt.md \
  design_changes/design-change-1-r7-baseline.md \
  design_changes/change-1-apply-pack.md
```

Actual output:

```text
fb859db6bd4161fc989b226717d9ea3df1a38629dd4c74e5d23a528b5a2d0f83  design.md
144c210f2e42c9a5de6a04c3002035c80d4a71455b23be0f48fd7576c084fd44  benchmark-full-autonomy-prompt.md
fe4f4f80d6615d7bbd2e7f4ce38d2d1a2e19a61b0e6f7c654679beb3e0296db7  design_changes/design-change-1-r7-baseline.md
4593e7bf47ac44df4da68781d922d131c3c9ca85295198c467ed5e532aa739e0  design_changes/change-1-apply-pack.md
```

Result: PASS. All four values equal the organizer-provided fingerprints.

## Group 1 Fingerprint Evidence

Command:

```sh
sha256sum llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final-r7.md \
  llvm_optimize_docs/m1-workorder-v2.md
```

Actual output:

```text
80f9d564f1a2aa4e29aed15057e08c23f7e7f89cb59931aa589825a006f4d131  llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final-r7.md
e27a5d32690876550fed24c644a39c43bd2530127535c8a1dfb05e87265ece11  llvm_optimize_docs/m1-workorder-v2.md
```

Content-gate output:

```text
spec_R7_full=1
spec_R6_full=0
workorder_R7b_full=1
workorder_VM_sizeof=1
workorder_LinkOnceAny=0
```

Result: PASS. The mtime gate is not used.

## Group 2 Evidence

Command:

```sh
sha256sum llvm_optimize_docs/final-gate-arbitration-v1.5.md \
  llvm_optimize_docs/freeze-scan-log.txt
```

Actual output:

```text
506c5cd91e38c15d55cec26434eadb3b84829996c60d62d12ca3fa91fdc3a9ef  llvm_optimize_docs/final-gate-arbitration-v1.5.md
840491bbf1d77b430081399548d5744ab75e02eddb6f2394edd9a63a91ee4779  llvm_optimize_docs/freeze-scan-log.txt
```

Content-gate output:

```text
freeze_class4=1
```

Result: PASS.

## Group 3 Patch Evidence

Current baseline:

- GCC: `gcc-c99-inline-fallback-r7b-full.patch`
- Clang: `clang-c99-inline-fallback-r7b-full.patch`

Historical application order:

- GCC: R5 full -> R5-to-R6 -> R6-to-R7 -> R7-to-R7b.
- Clang: R5 full -> R5-to-R6 -> R6-to-R7. Clang R7 and R7b full
  patches are byte-identical.

Actual SHA-256 output:

```text
eb7f875c0950531e70a88a3427c9397d84633666be80eade2e8ff1800a1e2ea4  clang-c99-inline-fallback-r5-full.patch
99a7869444040a58d071dc679a310d7f75dde6df081ac0bdad840eb9f7bde77c  clang-c99-inline-fallback-r5-to-r6.patch
03e1baaef49510d324ecd7d729bb73901e3f8ed9e97a368a4b5647d95f23e34e  clang-c99-inline-fallback-r6-to-r7.patch
79a4904acef18cde5d115aaf0e036d28b8d68b524329a4312318b90fd50260f8  clang-c99-inline-fallback-r7-full.patch
79a4904acef18cde5d115aaf0e036d28b8d68b524329a4312318b90fd50260f8  clang-c99-inline-fallback-r7b-full.patch
846523302446de4d0010ff8294a82763325cd3418ab09db49d4c76367f21a569  gcc-c99-inline-fallback-r5-full.patch
d63e70fe8fcf11a1304769178f11149a191c4a2ea97baff3163c2d39a4a1a230  gcc-c99-inline-fallback-r5-to-r6.patch
3ae0ccff8008cd25a14644628afd1dfc1ac08b6917635305bf07943a8cdb0231  gcc-c99-inline-fallback-r6-to-r7.patch
95836d1bef3da890c4388784a8d9f1c68de1dc20043189c48cdb1f6e75fd4e36  gcc-c99-inline-fallback-r7-full.patch
d043ee70c09e6ae83fc3db4e886bc622e3676f85a2ade2c776784dad96c73d21  gcc-c99-inline-fallback-r7-to-r7b.patch
fa852ebdd1512d6e52f40d8e71db5988df5b4eb5f9e1ce36d9f1bf95873b6fc4  gcc-c99-inline-fallback-r7b-full.patch
```

Temporary-index apply and tree-equivalence output:

```text
GCC-R7b apply gcc-c99-inline-fallback-r5-full.patch=PASS
GCC-R7b apply gcc-c99-inline-fallback-r5-to-r6.patch=PASS
GCC-R7b apply gcc-c99-inline-fallback-r6-to-r7.patch=PASS
GCC-R7b apply gcc-c99-inline-fallback-r7-to-r7b.patch=PASS
GCC-R7b apply gcc-c99-inline-fallback-r7b-full.patch=PASS
GCC-R7b tree_equal=PASS stack_tree=c5c55e8f7d04220fafb0196e8c3d6309117d8f71 full_tree=c5c55e8f7d04220fafb0196e8c3d6309117d8f71
CLANG-R7b apply clang-c99-inline-fallback-r5-full.patch=PASS
CLANG-R7b apply clang-c99-inline-fallback-r5-to-r6.patch=PASS
CLANG-R7b apply clang-c99-inline-fallback-r6-to-r7.patch=PASS
CLANG-R7b apply clang-c99-inline-fallback-r7b-full.patch=PASS
CLANG-R7b tree_equal=PASS stack_tree=6289ca354d1fe26d4df3c6ada43f1e7d19f02aab full_tree=6289ca354d1fe26d4df3c6ada43f1e7d19f02aab
CLANG R7-full_vs_R7b-full byte_equal=PASS
```

Result: PASS.

## Group 4 Verification Assets

Collected:

- R4 report, all artifacts/cases, and all runners.
- R5 report, six assertion tables, all artifacts/cases, and all runners.
- R6 report, assertion tables, all artifacts/cases, and all runners.
- R7 report, assertion tables, all artifacts/cases, and all runners.
- R7b report, assertion tables, directed address-only evidence, resident
  summaries, patch validation log, and runner.

Three R5 artifact symlinks pointed to absolute host paths outside the workspace.
They were omitted from staging so the archive remains self-contained. Their
exact paths are preserved in `verification/EXTERNAL_LINKS_REMOVED.md`; the
original R5 result directory still contains them unchanged.

Latest captured R7b summary:

```text
warning matrix=62/62 PASS
warning plus unevaluated=78/78 PASS
R7 targeted=33 PASS, 4 records, 0 FAIL
VLA=48/48 PASS
Release finalization=12/12 PASS
Address matrix=44/44 PASS
resident suites=10/10 PASS
```

`verification/CASES_INDEX.md` maps each specification section 5 item. Its
MISSING section records:

```text
T3c block-scope declaration coverage
C23 language-mode variants
C++ three-option silent no-op coverage, including -Werror
```

Result: PARTIAL by explicit missing-asset accounting; no fixture was invented.

## Group 5 Operation Package Evidence

The complete R6 operation package, including the offline dependency payload,
is present. The frozen change record permits this dependency closure to be
reused unchanged for R7/R7b packaging.

Command:

```sh
llvm_optimize_docs/operation-package/verify-delivery.sh
```

Actual terminal output:

```text
sources/llvm-21.1.1-1/llvm-21.1.1.tar.gz: OK
sources/gcc-aarch64-14.2.0-0/mpc-1.2.1.tar.gz: OK
sources/gcc-armv7l-14.2.0-0/mpc-1.2.1.tar.gz: OK
patches/gcc-r6-gbs-packaging.patch: OK
sources/gcc-aarch64-14.2.0-0/gcc-armv7l.spec: OK
sources/gcc-armv7l-14.2.0-0/gcc-armv7l.spec: OK
sources/gcc-aarch64-14.2.0-0/gcc.spec: OK
sources/gcc-armv7l-14.2.0-0/gcc.spec: OK
sources/llvm-21.1.1-1/llvm.manifest: OK
sources/gcc-aarch64-14.2.0-0/gcc-14.2.0.tar.bz2: OK
patches/gcc-c99-inline-fallback-r6-full.stat: OK
patches/clang-c99-inline-fallback-r6-full.patch: OK
sources/llvm-21.1.1-1/clang-c99-inline-fallback-r6-full.patch: OK
r6-offline-dependencies-x86_64.tar: OK
offline-deps-extra/binutils-aarch64-2.43-2.1.x86_64.rpm: OK
sources/gcc-armv7l-14.2.0-0/gcc-14.2.0.tar.bz2: OK
patches/clang-c99-inline-fallback-r5-to-r6.patch: OK
patches/gcc-c99-inline-fallback-r6-full.patch: OK
sources/gcc-aarch64-14.2.0-0/gcc-c99-inline-fallback-r6-full.patch: OK
sources/gcc-armv7l-14.2.0-0/gcc-c99-inline-fallback-r6-full.patch: OK
sources/gcc-aarch64-14.2.0-0/pre_checkin.sh: OK
sources/gcc-armv7l-14.2.0-0/pre_checkin.sh: OK
sources/llvm-21.1.1-1/llvm.spec: OK
patches/llvm-r6-gbs-packaging.patch: OK
patches/clang-c99-inline-fallback-r6-full.stat: OK
patches/gcc-c99-inline-fallback-r5-to-r6.patch: OK
sources/gcc-aarch64-14.2.0-0/gcc-riscv64.spec: OK
sources/gcc-armv7l-14.2.0-0/gcc-riscv64.spec: OK
sources/gcc-aarch64-14.2.0-0/gcc-aarch64.spec: OK
sources/gcc-armv7l-14.2.0-0/gcc-aarch64.spec: OK
sources/gcc-aarch64-14.2.0-0/gcc-armv7hl.spec: OK
sources/gcc-armv7l-14.2.0-0/gcc-armv7hl.spec: OK
sources/gcc-aarch64-14.2.0-0/gmp-6.2.1.tar.bz2: OK
sources/gcc-armv7l-14.2.0-0/gmp-6.2.1.tar.bz2: OK
sources/gcc-aarch64-14.2.0-0/gcc.manifest: OK
sources/gcc-armv7l-14.2.0-0/gcc.manifest: OK
sources/gcc-aarch64-14.2.0-0/isl-0.24.tar.bz2: OK
sources/gcc-armv7l-14.2.0-0/isl-0.24.tar.bz2: OK
sources/gcc-aarch64-14.2.0-0/mpfr-4.1.0.tar.bz2: OK
sources/gcc-armv7l-14.2.0-0/mpfr-4.1.0.tar.bz2: OK
checking file gcc/c-family/c.opt
checking file gcc/c/c-decl.cc
checking file gcc/c/c-parser.cc
checking file gcc/c/c-tree.h
checking file gcc/c/c-typeck.cc
checking file clang/include/clang/Basic/DiagnosticGroups.td
checking file clang/include/clang/Basic/DiagnosticSemaKinds.td
checking file clang/include/clang/Basic/LangOptions.def
checking file clang/include/clang/Driver/Options.td
checking file clang/lib/CodeGen/CodeGenModule.cpp
checking file clang/lib/Driver/ToolChains/Clang.cpp
R6 delivery verification passed.
```

Result: PASS. No privileged build was executed.

## Source Hygiene

Actual output:

```text
[gcc]
[llvm]
```

Both `git status --short` sections are empty. Packaging did not modify either
source worktree or any original result directory.
