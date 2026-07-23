# R6 assertion tables

All rows below passed. `symbol`, `disasm`, and `runtime` refer respectively
to symbol-table/relocation inspection, generated assembly or disassembly,
and the linked ARM binary executed under QEMU.

## Task 2: VLA reference matrix

| Case | Compilers | Optimization | Link mode | Cells | Expected result | Symbol | Disasm | Runtime |
|---|---|---|---|---:|---|---|---|---|
| `sizeof(int[consume(f)])` | GCC, Clang | O0, O2, Os | non-LTO, LTO | 12 | exit fallback; no `.c99if`; external `f`; cross-TU `&f` identity | pass | pass | pass |
| VM `typeof(int[consume(f)])` | GCC, Clang | O0, O2, Os | non-LTO, LTO | 12 | exit fallback; no `.c99if`; external `f`; cross-TU `&f` identity | pass | pass | pass |
| fixed `sizeof(&f)` | GCC, Clang | O0, O2, Os | non-LTO, LTO | 12 | keep fallback; `.c99if` definition; no external `f` | pass | pass | pass |
| fixed `typeof(f)` | GCC, Clang | O0, O2, Os | non-LTO, LTO | 12 | keep fallback; `.c99if` definition; no external `f` | pass | pass | pass |

Result: **48/48 pass**. Every VM row linked against the R3-style provider,
called `consume`, compared the consumer-side function pointer with provider
`&f`, and exited 0.

### Unevaluated and selection regression grid

| Form | GCC | Clang | Frozen expectation |
|---|---|---|---|
| fixed `sizeof` | pass | pass | fallback |
| fixed `typeof` | pass | pass | fallback |
| `_Generic` selected call | pass | pass | fallback |
| `_Generic` unselected address | pass | pass | fallback |
| `_Generic` default-first form | pass | pass | fallback |
| constant false `?:` address branch | pass | pass | fallback |
| `_Generic` selected address | pass | pass | exit, external `f` |
| runtime address | pass | pass | exit, external `f` |

Result: **16/16 pass**, zero regression.

Evidence: `artifacts/r6-vla-matrix/assertions.csv`,
`artifacts/r6-vla-matrix/semantic-16.csv`, and the per-cell `.sym`, `.dis`,
`.s`, `.run.log`, and link logs in the same directory.

## Task 3: frozen baseline differences

| Construction | Compiler | Frozen result | `.c99if` defs | original `f` UND | Call binding | Runtime | Status |
|---|---|---|---:|---:|---|---:|---|
| `(void)f;` then call | GCC | exit fallback | 0 | 1 | external `f` | 0 | pass |
| `(void)f;` then call | Clang | rewrite | 1 | 0 | `f.c99if` | 0 | pass |
| `if (0) { p = f; }` then call | GCC | exit fallback | 0 | 1 | external `f` | 0 | pass |
| `if (0) { p = f; }` then call | Clang | rewrite | 1 | 0 | `f.c99if` | 0 | pass |

Result: **4/4 record cells pass**. These are intentional, safe frontend
differences rather than parity failures. Symbol, disassembly, runtime, and
diagnostic negative evidence all passed.

Evidence: `artifacts/r6-baseline-differences/assertions.csv` and per-cell
logs in that directory.

## Task 4: Release finalization

| Shape | O0 | O2 | Expected final state | Metadata/IR | Object/disasm |
|---|---|---|---|---|---|
| self recursion | pass | pass | one `.c99if`, no original references | pass | pass |
| mutual recursion | pass | pass | one candidate `.c99if`, no original references | pass | pass |
| late deferred candidate user | pass | pass | two `.c99if`, no original references | pass | pass |
| late address user | pass | pass | exit; original references retained | pass | pass |
| `__attribute__((annotate))` candidate | pass | pass | annotation points to `.c99if`; no original resurrection | pass | pass |
| `-fcoverage-mapping` candidate | pass | pass | coverage finalization consistently names `.c99if` | pass | pass |

Result: **12/12 pass**. The original four shapes account for the requested
8 cells; annotate and coverage add 4 cells.

Evidence: `artifacts/r6-release-finalization/assertions.csv`, emitted LLVM
IR, symbol tables, disassembly, and diagnostics in that directory.

## Task 5: T16c linker diagnostics

| Archive compiler | Main compiler | Linker | `.c99if` warning/error | Other diagnostics | Runtime | Status |
|---|---|---|---:|---:|---:|---|
| GCC | Clang | bfd | 0 | 1 GNU-stack warning | 0 | pass |
| GCC | Clang | LLD | 0 | 0 | 0 | pass |
| Clang | GCC | bfd | 0 | 1 GNU-stack warning | 0 | pass |
| Clang | GCC | LLD | 0 | 0 | 0 | pass |

Result: **4/4 pass**. Neither linker emitted any warning or error containing
`.c99if`; the two bfd-only diagnostics are unrelated executable-stack notes.

Evidence: `artifacts/r6-t16c-linker-warnings/assertions.csv` and linker logs
in that directory.

## R5 resident regression suites

| Suite group | Result |
|---|---|
| R5 inline parity, GNU inline/fortify, linkage/LTO, reason, release, unevaluated | 6/6 pass |
| R4 address, attribute, GCC accounting, warning resident suites | 4/4 pass |

The attribute suite retains the documented GCC 14 native weak-inline
baseline (13/14 internal cells, suite exit 1); the R6 classifier confirms it
is the same known baseline and reports the suite as pass. No new failure was
introduced.

Evidence: `artifacts/r6-r5-resident-regressions/assertions.csv` and suite
logs in that directory.
