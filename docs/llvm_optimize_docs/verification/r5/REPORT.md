# R5 C99 inline fallback verification report

Date: 2026-07-22

## Verdict

**Source/behavior: GO. Release exit: NO-GO (infrastructure blocked).**

All six R5 fix tables pass (57/57), the R4 address matrix passes 44/44,
and the warning matrix passes 60/60 (76/76 after adding the 16 R9 rows).
The R4 attribute matrix remains 13/14: its only failure is the already
documented GCC 14 direct `__attribute__((weak)) inline` native behavior.
There is no new functional regression.

Final RPM production could not run in the current Codex sandbox. Both GBS
flows exported the exact R5 patch, resolved the offline dependency graph,
then failed before `%prep` because `sudo` cannot elevate under the sandbox's
`no_new_privileges` policy. Therefore the prompt's final-RPM exit criterion is
not satisfied, even though the same sources were fully built locally.

## Implemented fixes

1. Clang fallback definitions now use `linkonce_odr`, hidden visibility, and
   a same-name COMDAT. Optimized fallback bodies retain normal inlining.
2. Clang performs one final module-wide runtime-use analysis near the end of
   `CodeGenModule::Release()`, after deferred emission, then renames only the
   candidates whose final users are all direct calls. No early RAUW is used.
3. Clang candidate and inventory classification excludes `GNUInlineAttr`
   found on any redeclaration.
4. Clang diagnostics use final CodeGen IR users. GCC excludes unevaluated
   contexts and suppresses all `_Generic` associations while parsing, then
   records only the selected expression.
5. Both compilers emit ordered reason sets (`weak`, `visibility`, `alias`,
   `ifunc`, `used`, `constructor`, `section`, `address-taken`) while preserving
   independent R6/R7 diagnostics.
6. GCC's non-call query is side-effect free; `mark_address_taken()` runs only
   on the apply path. Pure warning mode is byte-identical to baseline.

## Six assertion tables

| Fix | Result | Main evidence |
|---|---:|---|
| 1 linkage/inlining/LTO/parity | 14/14 | `assertion-tables/fix1-linkage-inline-parity.csv` |
| 2 Release finalization | 8/8 | `assertion-tables/fix2-release-finalization.csv` |
| 3 GNU inline/fortify | 6/6 | `assertion-tables/fix3-gnu-inline-fortify.csv` |
| 4 unified runtime-use criterion | 16/16 | `assertion-tables/fix4-runtime-use-matrix.csv` |
| 5 reason sets and R6/R7 | 6/6 | `assertion-tables/fix5-reason-set-native-diagnostics.csv` |
| 6 query side effects and PCH | 7/7 | `assertion-tables/fix6-query-side-effects-pch.csv` |

### Fix 1 details

- O0 IR: exactly one `define linkonce_odr hidden @tiny.c99if` and COMDAT.
- O2/Os: both GCC and Clang fully inline the small fallback; zero `.c99if`.
- Divergent a/b: native, ThinLTO, and full LTO all run with exit 0; one selected
  body is accepted and neither `f` nor `f.c99if` is undefined.
- Real-source parity corpus: compiler-rt `extendsfdf2.c`, `extendhfsf2.c`, and
  `truncdfsf2.c`, which exercise the header inline implementations in
  `fp_extend_impl.inc` and `fp_trunc_impl.inc`.

| Source | Opt | inline off/on | missed off/on | decision diff | text off/on | delta |
|---|---|---:|---:|---:|---:|---:|
| extendsfdf2.c | O2 | 8/8 | 0/0 | 0 | 129/129 | 0 |
| extendsfdf2.c | Os | 8/8 | 0/0 | 0 | 121/121 | 0 |
| extendhfsf2.c | O2 | 9/9 | 1/1 | 0 | 117/117 | 0 |
| extendhfsf2.c | Os | 9/9 | 1/1 | 0 | 114/114 | 0 |
| truncdfsf2.c | O2 | 7/7 | 0/0 | 0 | 336/336 | 0 |
| truncdfsf2.c | Os | 7/7 | 0/0 | 0 | 334/334 | 0 |

The restored workspace did not contain the full libtpl-egl source tree, so the
parity corpus uses three production compiler-rt translation units rather than
reconstructing libtpl from prior symbol-only artifacts.

### Fixes 2-6 details

- Release matrix: self recursion, static-helper mutual recursion, late
  candidate user, and late address user, each at O0/O2, pass 8/8.
- GNU inline/fortify: plain and extern GNU-inline redeclarations plus Tizen
  glibc `_FORTIFY_SOURCE` `memcpy`/`sprintf` coverage pass 6/6 with zero
  fallback symbol or inventory diagnostic.
- Runtime-use matrix: `sizeof`, `typeof`, selected/unselected `_Generic`,
  default-first unselected `_Generic`, constant-false address, selected
  address, and real address pass for both compilers (16/16).
- Reason matrix: `weak+address-taken`, `visibility+R6`, and `used+R7b` match
  across GCC/Clang and retain the native diagnostics (6/6).
- Pure `-Wc99-inline-fallback` object hashes equal baseline for both compilers:
  GCC `44605323...6144ee`, Clang `037bfd48...445d`.

## R4 regression

| Matrix | Result | Notes |
|---|---:|---|
| Address/link/run | 44/44 | bfd, lld, mixed orders, GCC LTO, Clang Thin/full LTO; QEMU runtime |
| Warning | 60/60 | inventory/audit/exclusion counts and symbols |
| Warning + R9 expansion | 76/76 | 60 R4 rows plus 16 R5 runtime-use rows |
| GCC reference accounting | 4/4 | direct/parenthesized call and two address forms |
| Attribute | 13/14 | same R4-known GCC direct weak-attribute failure; no new failure |

The W4 shared-library checks are included in the passing case-b address rows.
The direct weak-attribute failure is GCC 14's native `handle_weak_attribute`
behavior; `#pragma weak` passes and is used for the R5 stacked-reason test.

## PCH inventory

The scan covers the successful R4 GCC/LLVM GBS logs, the R5 GBS attempt logs,
and six GCC/LLVM packaging spec/include/config files.

- Actual successful-build compiler command lines scanned: 3,541.
- Explicit `-x c-header`, `-include-pch`, `-emit-pch`, `.gch`, or `.pch`
  invocations: 0 (0.0000%).
- Packaging PCH references: 0/6 files.
- R5 attempt logs contain no compiler commands because chroot setup was
  blocked before `%prep`.
- `pch.cc`, `pch.o`, and `c-pch.o` references are compiler implementation
  objects, not package PCH creation or consumption.

Evidence: `artifacts/r5-pch-inventory/summary.txt` and
`artifacts/r5-pch-inventory/build-log-inventory.csv`.

## Build evidence

### Local full builds

- GCC 14.2.0: `make -j4 all-gcc` completed; final ARM ELF tests use the local
  R5 `xgcc` with the R4 chroot's ARM binutils only as assembler/linker tools.
- Clang 21.1.1: `ninja -j4 clang` completed 3211/3211 initially and the final
  incremental rebuild completed 4/4.

The local GCC configure initially ran without a target assembler and recorded
`HAVE_GAS_HIDDEN=0`, `HAVE_COMDAT_GROUP=0`, and empty generated as/ld paths.
For package-equivalent tests only, those generated build-tree probes/paths
were set to the actual R4 ARM binutils capabilities. No source patch changed.

### GBS packaging

- GCC used `gbs.conf`; LLVM used `gbs_llvm.conf`.
- Both used isolated buildroots under this result directory and offline RPM
  caches copied from the successful R4 buildroots.
- Exported patch SHA-256 values exactly match the delivered full patches.
- Selective extraction from each exported source archive plus
  `patch --dry-run -p1` passes for every modified file:
  `artifacts/gcc-prep-dry-run.log`, `artifacts/llvm-prep-dry-run.log`.
- Both dependency graphs resolve with no cycle.
- Both formal builds then fail only at chroot initialization:
  `sudo: The "no new privileges" flag is set`.

Logs: `logs/gbs-gcc-r5-final.log`, `logs/gbs-llvm-r5-final.log`.

## Delivered patches

| Patch | SHA-256 |
|---|---|
| `patches/gcc-c99-inline-fallback-r5-full.patch` | `846523302446de4d0010ff8294a82763325cd3418ab09db49d4c76367f21a569` |
| `patches/gcc-c99-inline-fallback-r5-incremental-from-r4.patch` | `83f2b72cb5e9b5ce2c29d3417c88504c6b2b091e215054dcf3b300410c2eb3c5` |
| `patches/clang-c99-inline-fallback-r5-full.patch` | `eb7f875c0950531e70a88a3427c9397d84633666be80eade2e8ff1800a1e2ea4` |
| `patches/clang-c99-inline-fallback-r5-incremental-from-r4.patch` | `965fcb45aa06f1ee2228353697d869b0518f400d73e6484cda48dad47e732d60` |

All four pass `git apply --check` against their intended base (main or R4).
Both full-patch hashes also exactly equal `git diff --binary` from the final
source worktrees.

## Isolation

- Main GCC tree remains clean.
- Main LLVM pre-existing changes remain untouched:
  `packaging/llvm.spec`, `packaging/mlgo_pkg_fingerprint.txt`, and
  `packaging/mlgo_verify_assets.tar.gz`.
- Temporary `tmpdir=/tmp` adaptations were removed from the original
  `gbs.conf` and `gbs_llvm.conf`; the result-local `.gbs.conf` is retained so
  depanneur's child `gbs export` can be rerun inside a writable temp directory.
