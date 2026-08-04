#!/usr/bin/env bash
# Ported meta-runner（来源：verification/r7/scripts/run_r7_r5_resident_regressions.sh）
# 调用 tests/runners/ 下 10 个移植套件并汇总。环境变量接口保留。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/r7-r5-resident-regressions"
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
  bash "$WS/tests/runners/$suite" >"$OUT/$suite.log" 2>&1
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    printf '%s,pass,0,zero_regression\n' "$suite" >>"$OUT/assertions.csv"
  elif [ "$suite" = run_r4_attribute_matrix.sh ] && \
       [ "$(grep -cE ',fail,' "$WS/tests/results/r4-attribute-matrix/assertions.csv" || true)" -eq 1 ] && \
       grep -qE '^gcc,weak_attr,fail,' \
         "$WS/tests/results/r4-attribute-matrix/assertions.csv"; then
    printf '%s,pass,%s,known_baseline_gcc14_weak_inline_13_of_14\n' \
      "$suite" "$rc" >>"$OUT/assertions.csv"
  else
    printf '%s,fail,%s,suite_failed\n' "$suite" "$rc" >>"$OUT/assertions.csv"
    overall=1
  fi
done

exit "$overall"
