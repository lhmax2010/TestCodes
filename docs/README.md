# Benchmark Dependency Bundle

Unpacking the delivery archive produces this complete `docs/` directory. The
organizer only needs to replace `{CANDIDATE_ID}` in
`benchmark-full-autonomy-prompt.md` before distributing a candidate task.

## Integrity Check

From this directory, run:

```sh
sha256sum -c SHA256SUMS.txt
```

`SHA256SUMS.txt` covers every regular payload and metadata file except itself.
`FILELIST.txt` gives the package-relative path, byte size, and role for every
regular file covered by the checksum list.

## Design Authority

The technical design basis is limited to:

1. `design.md`
2. `llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final-r7.md`
3. `llvm_optimize_docs/m1-workorder-v2.md`

`llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final.md` is a byte-identical
compatibility copy of the R7-named specification, provided because the frozen
`design.md` attachment label uses the unsuffixed name. It is not the older R6
text.

Files under `design_changes/`, the arbitration record, freeze log, and
verification reports document provenance and accepted changes. They do not
replace the three design-authority files above.

## Implementation Baseline

The current baseline is R7b:

- Clang: `clang-c99-inline-fallback-r7b-full.patch`
- GCC: `gcc-c99-inline-fallback-r7b-full.patch`

The historical R5, R5-to-R6, R6-to-R7, R7 full, and GCC R7-to-R7b patches are
also included for auditability. For GCC, the historical stack through
`gcc-c99-inline-fallback-r7-to-r7b.patch` is tree-equivalent to the R7b full
patch. For Clang, R7 full and R7b full are byte-identical.

The `operation-package/` directory is the frozen R6 GBS operation and offline
dependency closure. It is reusable as build input, but its embedded R6 source
patches are not the current implementation baseline; use the R7b patches from
the top-level `patches/` directory when evaluating the current code.

## Verification Assets

`llvm_optimize_docs/verification/CASES_INDEX.md` maps specification section 5
to packaged runners, fixtures, evidence, and expected results. Its `MISSING`
section is authoritative for absent executable assets; no replacement tests
were synthesized during packaging.

