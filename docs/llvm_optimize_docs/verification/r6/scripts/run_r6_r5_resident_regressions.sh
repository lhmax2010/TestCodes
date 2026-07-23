#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
R5="$(dirname "$ROOT")/codex-verification-r5-results-20260722"
OUT="$ROOT/artifacts/r6-r5-resident-regressions"
GCC="$ROOT/scripts/gcc-r6-local-wrapper.sh"
CLANG="$ROOT/scripts/clang-r6-local-wrapper.sh"
TOOLROOT=/home/linhao/GBS-ROOT-TOOLCHAIN-GCC-R4-20260714/local/BUILD-ROOTS/scratch.x86_64.0

mkdir -p "$OUT"
printf '%s\n' 'suite,status,exit_code,detail' >"$OUT/assertions.csv"

suites=(
  run_r5_inline_parity.sh
  run_r5_gnu_inline_fortify.sh
  run_r5_linkage_lto.sh
  run_r5_reason_matrix.sh
  run_r5_release_matrix.sh
  run_r5_unevaluated_matrix.sh
  run_r4_address_matrix.sh
  run_r4_attribute_matrix.sh
  run_r4_gcc_reference_accounting.sh
  run_r4_warning_matrix.sh
)

overall=0
for suite in "${suites[@]}"; do
  printf 'running %s\n' "$suite"
  set +e
  GCC="$GCC" CLANG="$CLANG" INSTALL="$TOOLROOT" \
    LD_LIBRARY_PATH="$TOOLROOT/usr/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    bash "$R5/scripts/$suite" \
    >"$OUT/$suite.log" 2>&1
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    printf '%s,pass,0,zero_regression\n' "$suite" >>"$OUT/assertions.csv"
  elif [ "$suite" = run_r4_attribute_matrix.sh ] && \
       [ "$(rg -c ',fail,' "$R5/artifacts/r4-attribute-matrix/assertions.csv" || true)" -eq 1 ] && \
       rg -q '^gcc,weak_attr,fail,' \
         "$R5/artifacts/r4-attribute-matrix/assertions.csv"; then
    printf '%s,pass,%s,known_baseline_gcc14_weak_inline_13_of_14\n' \
      "$suite" "$rc" >>"$OUT/assertions.csv"
  else
    printf '%s,fail,%s,suite_failed\n' "$suite" "$rc" \
      >>"$OUT/assertions.csv"
    overall=1
  fi
done

exit "$overall"
