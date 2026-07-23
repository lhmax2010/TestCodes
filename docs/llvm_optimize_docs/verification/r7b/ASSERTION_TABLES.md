# R7b Assertion Tables

## Address-Only Arbitration

Runner: `scripts/run_r7b_address_only.sh`

Raw table: `artifacts/address-only/assertions.csv`

| Compiler | Status | `.c99if` | UND `f` | address relocation | exclusion count | reason |
|---|---|---:|---:|---:|---:|---|
| GCC | PASS | 0 | 1 | 1 | 1 | `address-taken` |
| Clang | PASS | 0 | 1 | 1 | 1 | `address-taken` |

Per-compiler evidence:

- `{gcc,clang}.compile.log`: exactly one exclusion diagnostic.
- `{gcc,clang}.symbols.txt`: external undefined `f`, no `f.c99if`.
- `{gcc,clang}.relocations.txt`: address relocation targets `f`.
- `{gcc,clang}.disassembly.txt`: object-level binding evidence.

## Warning Matrix

Snapshot: `artifacts/resident-summaries/warning-62.csv`

The added rows are:

```
gcc,address_only,referenced,fW,pass,0,0,1,address-taken,0,ok
clang,address_only,referenced,fW,pass,0,0,1,address-taken,0,ok
```

All original 60 rows remain PASS. With the 16 unevaluated rows, resident
warning coverage is 78/78.

## Restored Expectations

Snapshot: `artifacts/resident-summaries/gcc-reference-accounting.csv`

```
explicit_address,pass,no,yes,yes
global_initializer,pass,no,yes,yes
```

The final `yes` is the required `address-taken` exclusion warning.

## Resident Matrices

| Snapshot | Rows | Result |
|---|---:|---:|
| `r7-targeted.csv` | 37 | 33 PASS + 4 records |
| `vla-48.csv` | 48 | PASS |
| `semantic-16.csv` | 16 | PASS |
| `release-12.csv` | 12 | PASS |
| `record-4.csv` | 4 | PASS |
| `t16c-4.csv` | 4 | PASS |
| `address-44.csv` | 44 | PASS |
| `resident-suites.csv` | 10 | PASS |
| `warning-62.csv` | 62 | PASS |
| `gcc-reference-accounting.csv` | 4 | PASS |

## Patch Validation

Raw result: `logs/patch-validation.txt`

```
gcc full=PASS stacked=PASS tree_equal=PASS tree=c5c55e8f7d04220fafb0196e8c3d6309117d8f71
clang source_delta=none r7_full_equals_r7b_full=PASS
```

## Reproduction

```
scripts/run_r7b_address_only.sh
../codex-verification-r7-results-20260723/scripts/run_r7_targeted_assertions.sh
../codex-verification-r7-results-20260723/scripts/run_r7_vla_matrix.sh
../codex-verification-r7-results-20260723/scripts/run_r7_release_finalization.sh
../codex-verification-r7-results-20260723/scripts/run_r7_baseline_differences.sh
../codex-verification-r7-results-20260723/scripts/run_r7_t16c_linker_warnings.sh
../codex-verification-r7-results-20260723/scripts/run_r7_r5_resident_regressions.sh
```
