# R7b GCC Exclusion Diagnostic Report

Date: 2026-07-23

## Verdict

R7R arbitration decision A is implemented and verified.

The GCC R7 direct-call precondition no longer returns before R9 exclusion
classification. A referenced address-only candidate under `-f+-W` now remains
external, is not rewritten, and emits exactly one `address-taken` exclusion
warning, matching the specification and Clang.

- GCC base commit: `c7b009d4bfb62e6d798f6c37165765668bf5a10c`
- R7 input patch:
  `gcc-c99-inline-fallback-r7-full.patch`
- Clang source delta: none
- Specification files: unchanged

## Source Diff

`maybe_apply_c99_inline_fallback` now has this order:

1. Check feature enablement and candidate eligibility.
2. Compute runtime non-call use and all blocking reasons.
3. Emit an exclusion warning and return when reasons are present.
4. Require a recorded reference and at least one direct call.
5. Perform the fallback rewrite.

The R7-to-R7b patch changes only `gcc/c/c-decl.cc`: 5 insertions and
3 deletions.

## Arbitration Discipline

The two GCC reference-accounting expectations changed during R7 were restored:

- `explicit_address`: external `f`, no fallback, exclusion warning present.
- `global_initializer`: external `f`, no fallback, exclusion warning present.

No test expectation is weakened. The warning matrix now has two additional
`address_only + referenced + fW` rows, one for each compiler.

## Directed Assertion

| Compiler | `.c99if` definitions | external `f` | address relocations | exclusions | reason | Result |
|---|---:|---:|---:|---:|---|---|
| GCC | 0 | 1 | 1 | 1 | `address-taken` | PASS |
| Clang | 0 | 1 | 1 | 1 | `address-taken` | PASS |

Raw symbol, relocation, disassembly and diagnostic evidence is under
`artifacts/address-only/`.

## Regression Summary

| Matrix | Result |
|---|---:|
| Warning matrix, including two new rows | 62/62 PASS |
| GCC reference accounting | 4/4 PASS |
| Existing warning + unevaluated resident cells | 78/78 PASS |
| R7 targeted assertions | 33 PASS, 4 records, 0 FAIL |
| VLA matrix | 48/48 PASS |
| Unevaluated semantic matrix | 16/16 PASS |
| Release finalization | 12/12 PASS |
| Archived difference rows | 4/4 PASS |
| T16c | 4/4 PASS |
| Address matrix | 44/44 PASS |
| Resident suite summary | 10/10 PASS |

The frozen GCC 14 weak-inline attribute row remains the known 13/14 baseline;
R7b introduces no change there.

## Patch Delivery

| Patch | SHA-256 |
|---|---|
| `gcc-c99-inline-fallback-r7-to-r7b.patch` | `d043ee70c09e6ae83fc3db4e886bc622e3676f85a2ade2c776784dad96c73d21` |
| `gcc-c99-inline-fallback-r7b-full.patch` | `fa852ebdd1512d6e52f40d8e71db5988df5b4eb5f9e1ce36d9f1bf95873b6fc4` |
| `clang-c99-inline-fallback-r7b-full.patch` | `79a4904acef18cde5d115aaf0e036d28b8d68b524329a4312318b90fd50260f8` |

Applying GCC R7b full to the base and applying GCC R7 full followed by the
R7-to-R7b increment both produce Git tree
`c5c55e8f7d04220fafb0196e8c3d6309117d8f71`.

Clang R7b full is byte-identical to Clang R7 full because this arbitration
contains no Clang source change.
