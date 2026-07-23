# Verification Cases Index

This index maps every resident-regression item in specification section 5 to
the packaged executable runner, captured fixtures/evidence, and frozen
expectation. Paths are relative to this `verification/` directory.

The R7b baseline is the current implementation baseline. R4-R7 directories are
retained as historical evidence; `r7b/` contains the acceptance result for the
final GCC diagnostic correction.

| Spec section 5 item | Executable asset and evidence | Frozen expectation | Coverage |
|---|---|---|---|
| Address cross matrix, 44 cells | `r7/scripts/run_r4_address_matrix.sh`; `r7/artifacts/r4-address-matrix/` | All 44 cells pass; R3/R5 `&f` identity is preserved, expected undefined-link cells fail loudly, and all other cells have the recorded runtime result. | COVERED |
| Warning matrix, including unevaluated references | `r7/scripts/run_r4_warning_matrix.sh`; `r7/scripts/run_r5_unevaluated_matrix.sh`; `r7b/artifacts/resident-summaries/warning-62.csv`; `r7/artifacts/r5-unevaluated-matrix/` | Inventory/audit/exclusion counts and reason strings match the tables. R7b address-only `-f+-W` emits one `address-taken` exclusion on both compilers. The resident warning and unevaluated cells have zero failures. | COVERED |
| Release finalization: four shapes plus annotate/coverage | `r7/scripts/run_r7_release_finalization.sh`; `r7/artifacts/r7-release-finalization/` | Self recursion, mutual recursion, late deferred user, late address user, annotate, and coverage retain consistent renamed references with no stale original-name resurrection; 12/12 pass. | COVERED |
| R1 two GNU-inline variants and `_FORTIFY_SOURCE` | `r7/scripts/run_r5_gnu_inline_fortify.sh`; `r7/artifacts/r5-gnu-inline-fortify/` | GNU-inline behavior is unchanged and fortify integration remains valid; 6/6 pass. | COVERED |
| R8 attribute matrix | `r7/scripts/run_r4_attribute_matrix.sh`; `r7/artifacts/r4-attribute-matrix/` | Literal visibility/weak/used exclusions preserve baseline shape; pragma visibility does not become a literal exclusion. The frozen GCC direct weak-attribute row is a known record, not a failure. | COVERED |
| Combined reason set, three constructions | `r7/scripts/run_r5_reason_matrix.sh`; `r7/artifacts/r5-reason-matrix/` | Native reason sets and ordering match the assertion table for both compilers; 6/6 pass. | COVERED |
| Divergent body under non-LTO, ThinLTO, and full LTO | `r7/scripts/run_r5_linkage_lto.sh`; `r7/artifacts/r5-linkage-lto/` | Linkage, selected body, runtime value, and address identity match the recorded mode-specific expectations; 8/8 pass. | COVERED |
| Parity microbenchmark | `r7/scripts/run_r5_inline_parity.sh`; `r7/artifacts/r5-inline-parity/` | On/off inlining decisions are identical, `.text` delta is zero, and fully inlined cases leave no `.c99if`; 6/6 pass. | COVERED |
| Pure `-W` byte identity | `r7/scripts/run_r5_unevaluated_matrix.sh`; `r7/scripts/run_r7_targeted_assertions.sh`; `r7/artifacts/r5-unevaluated-matrix/*.warning_equivalence.sha256`; `r7/artifacts/r7-targeted/results/*sizeof_warning*` | Warning-only objects are byte-identical to no-warning baselines for GCC and Clang. | COVERED |
| T3 visibility has no pollution | `r7/scripts/run_r4_attribute_matrix.sh`; `r7/artifacts/r4-attribute-matrix/` | Explicit visibility exclusions remain baseline-identical and fallback visibility/group identity does not leak. | COVERED |
| T3b declaration order | `r7/scripts/run_r7_targeted_assertions.sh`; `r7/artifacts/pre-fix/cases/order_{before,after,extern_before}.c`; `r7/artifacts/r7-targeted/` | All three declaration-order forms retain the specified candidate/exclusion behavior on both compilers; 6/6 pass. | COVERED |
| T3c block-scope declarations | No dedicated block-scope fixture or runner was found in the packaged R4-R7b assets. | A block-scope declaration must not broaden candidate eligibility or change external identity. | **MISSING** |
| T9 address-taken exit | `r7/scripts/run_r4_gcc_reference_accounting.sh`; `r7/scripts/run_r4_address_matrix.sh`; corresponding artifacts | Runtime address use exits fallback, retains external `f`, and emits the address-taken exclusion when diagnostics are enabled. | COVERED |
| T16 mixed GCC/Clang link | `r7/scripts/run_r4_address_matrix.sh`; mixed GCC/Clang bfd and LLD modes in `r7/artifacts/r4-address-matrix/` | Both compiler directions preserve the recorded runtime and symbol identity; explicit fallback symbol/group keys agree. | COVERED |
| T16c archive boundary and linker diagnostics | `r7/scripts/run_r7_t16c_linker_warnings.sh`; `r7/artifacts/r7-t16c-linker-warnings/` | GCC-archive and Clang-archive directions pass under bfd and LLD; no `.c99if` warning or error is emitted; 4/4 pass. | COVERED |
| VLA reference matrix, 48 cells, plus difference records | `r7/scripts/run_r7_vla_matrix.sh`; `r7/scripts/run_r7_baseline_differences.sh`; `r7/artifacts/r7-vla-matrix/`; `r7/artifacts/r7-baseline-differences/` | VM `sizeof`/`typeof` references exit and retain external `f`; fixed unevaluated forms still rewrite; cross-TU `&f` identity holds. Frozen GCC/Clang difference rows are records; 48/48 plus 4/4 pass. | COVERED |
| T21 static scan and fallback-name collision | `r4/scripts/scan_c99if_symbols.sh`; `r4/artifacts/r4-c99if-scan/`; `r7/scripts/run_r7_targeted_assertions.sh`; `r7/artifacts/pre-fix/cases/asm_collision.c` | UND differences and `.c99if` inventory are reported without suffix distortion; same-TU fallback-name collision is diagnosed and never silently miscompiled. | COVERED |
| `-O0` variants | Address, warning, VLA, targeted, release, and reference-accounting runners above all contain explicit `-O0` cells. | The fallback and exclusion rules remain valid when normal inlining is disabled. | COVERED |
| C23 variants | No runner invokes `-std=c23`, `-std=gnu23`, `-std=c2x`, or `-std=gnu2x`; no dedicated C23 fixture was found. | C23 behavior must match the C99/C11 contract where applicable. | **MISSING** |
| C++ three options, including `-Werror` | No C++ fixture or runner invoking the three options was found. Compiler-source and toolchain-inventory text mentioning C++ is not executable verification evidence. | All three options must be silent no-ops in C++ mode, including under `-Werror`. | **MISSING** |

## Missing Assets

The package intentionally does not synthesize tests that were absent from the
frozen result directories. The following specification rows require new
executable assets before the section 5 suite can be called fully complete:

1. T3c block-scope declaration coverage.
2. C23 language-mode variants.
3. C++ three-option silent no-op coverage, including `-Werror`.

