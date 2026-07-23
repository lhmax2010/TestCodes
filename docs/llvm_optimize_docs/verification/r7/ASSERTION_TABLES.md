# R7 Assertion Tables

All paths below are relative to this result directory. The runner scripts are
the command record; per-cell compile, link, symbol, relocation, disassembly
and runtime outputs are retained beside each CSV.

## Targeted R7 Assertions

Runner: `scripts/run_r7_targeted_assertions.sh`

Raw table: `artifacts/r7-targeted/assertions.csv`

| Assertion | Cells | Result | Primary raw evidence |
|---|---:|---:|---|
| `f(0, f)` use-granularity and external identity | 6 | PASS | `results/{gcc,clang}.direct_call_argument.{O0,O2,Os}.*` |
| `_Generic(saved=f, f())` occurrence counting | 6 | PASS | `results/{gcc,clang}.generic_duplicate.{O0,O2,Os}.*` |
| Unreferenced candidate precondition | 2 | PASS | `results/{gcc,clang}.unreferenced.O0.*` |
| VLA nested constant-false branches | 4 | PASS | `results/{gcc,clang}.vla_{conditional,choose}_false.O0.*` |
| R3 declaration order, three forms | 6 | PASS | `results/{gcc,clang}.order_*` |
| Normal `main` explicit exclusion | 2 | PASS | `results/{gcc,clang}.main_normal.*` |
| `inline main`, plain and recursive | 4 | RECORD | `results/{gcc,clang}.main_{plain,recursive}.compile.log` |
| Clang fallback-name collision | 1 | PASS | `results/clang.asm_collision.compile.log` |
| Constructor/address reason parity | 2 | PASS | `results/{gcc,clang}.constructor_address.compile.log` |
| `sizeof` warning-only byte identity | 2 | PASS | `results/{gcc,clang}.sizeof_warning.{sha256.txt,compile.log}` |
| Valid alias remains non-candidate | 2 | PASS | `results/{gcc,clang}.alias_exclusion.*` |

Key object-level R7 values at O0:

| Case | Compiler | `.c99if` | `f` | Relocations |
|---|---|---:|---|---|
| `f(0, f)` | GCC | 0 | UND | `R_ARM_CALL f`, `R_ARM_ABS32 f` |
| `f(0, f)` | Clang | 0 | UND | `R_ARM_CALL f`, `R_ARM_GOT_PREL f` |
| `_Generic` | GCC | 0 | UND | call and saved address bind `f` |
| `_Generic` | Clang | 0 | UND | call and saved address bind `f` |

The linked runtime for every row above exited 0. The direct-call provider
checks the variadic function-pointer argument against its own `&f`; the
generic provider checks `saved == &f`.

## R6 Resident Assertions on R7

| Matrix | Raw table | Result |
|---|---|---:|
| VLA O0/O2/Os, LTO/non-LTO | `artifacts/r7-vla-matrix/assertions.csv` | 48/48 |
| Unevaluated and `_Generic` semantic set | `artifacts/r7-vla-matrix/semantic-16.csv` | 16/16 |
| Release finalization | `artifacts/r7-release-finalization/assertions.csv` | 12/12 |
| Baseline-difference record rows | `artifacts/r7-baseline-differences/assertions.csv` | 4/4 |
| T16c bfd/LLD negative diagnostics | `artifacts/r7-t16c-linker-warnings/assertions.csv` | 4/4 |

T16c has two archive directions and two linkers. Each row records
`c99if_link_diagnostics=0` and `total_link_diagnostics=0`; all runtime exits
are 0.

## R5 Resident Assertions on R7

Runner summary: `artifacts/r7-r5-resident-regressions/assertions.csv`

| Suite | Rows | Result |
|---|---:|---:|
| Inline parity | 6 | PASS |
| GNU inline and `_FORTIFY_SOURCE` | 6 | PASS |
| Linkage and LTO | 8 | PASS |
| Reason matrix | 6 | PASS |
| Release matrix | 8 | PASS |
| Unevaluated matrix | 16 | PASS |
| Address matrix | 44 | PASS |
| Attribute matrix | 14 | frozen 13/14 GCC weak-inline baseline |
| GCC reference accounting | 4 | PASS |
| Warning matrix | 62 | PASS |

Warning accounting is the original 60 warning rows, two R7b address-only
arbitration rows, and the 16 unevaluated rows: 78/78 pass. The original 76
resident cells remain unchanged and passing.

The GCC reference-accounting runner retains the arbitrated R9 expectation:
address-only uses with no direct call remain external and emit the
`address-taken` exclusion warning under `-f+-W`. The direct-call precondition
blocks only rewriting; it does not suppress the diagnostic path.

## Requested Decision Evidence

### Verification 2: GCC `_Generic`

R6 evidence:

- `artifacts/pre-fix/results/gcc.generic_duplicate.symbols.txt`
- `artifacts/pre-fix/results/gcc.generic_duplicate.relocations.txt`
- `artifacts/pre-fix/results/gcc.generic_duplicate.disassembly.txt`
- `artifacts/pre-fix/results/gcc.generic_duplicate.c.005t.original`

R7 evidence:

- `artifacts/r7-targeted/results/gcc.generic_duplicate.O0.symbols.txt`
- `artifacts/r7-targeted/results/gcc.generic_duplicate.O0.relocations.txt`
- `artifacts/r7-targeted/results/gcc.generic_duplicate.O0.disassembly.txt`
- `artifacts/r7-targeted/results/gcc.generic_duplicate.O0.run.log`

### Verification 5: R3 declaration order

For `order_before`, `order_after` and `order_extern_before`, both compilers
produce exactly one defined `GLOBAL DEFAULT f`, zero `.c99if`, and no fallback
diagnostic. The six rows are in `artifacts/r7-targeted/assertions.csv`.

### Verification 6a: Clang collision

R6 silently emitted `.c99if.1`. R7 compile exit is nonzero and the raw
diagnostic is:

```
error: cannot emit C99 inline fallback for 'f' because symbol f.c99if already exists
```

No output object and no numeric-suffix symbol are present.

### Verification 6e: warning-only `sizeof`

GCC baseline and warning-only object:

```
25e124cdf396859ae90c47e940bccb077323b9ba2840d75f2833fdd87d7c75ad
```

Clang baseline and warning-only object:

```
c29b9ee781a4da04b77c4b7dc9705b1a47e006c7bd5c9dfb44e5a96925d1aeae
```

Each hash occurs twice in its raw SHA file. Both warning logs are empty, and
neither object contains `f`, `.c99if`, or a related relocation.

## Reproduction Commands

```
scripts/run_r7_targeted_assertions.sh
scripts/run_r7_vla_matrix.sh
scripts/run_r7_release_finalization.sh
scripts/run_r7_baseline_differences.sh
scripts/run_r7_t16c_linker_warnings.sh
scripts/run_r7_r5_resident_regressions.sh
```

All were rerun after repairing the copied GCC build capability header.
