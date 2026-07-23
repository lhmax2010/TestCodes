#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/assertion-tables"
mkdir -p "$OUT"

printf '%s\n' \
  'area,assertion,mode,compiler,status,metric1,metric2,detail' \
  >"$OUT/fix1-linkage-inline-parity.csv"
awk -F, 'NR > 1 {
  printf "linkage,%s,%s,%s,%s,c99if=%s,undefined_f=%s,%s\n",
         $1, $2, $3, $4, $6, $7, $9
}' "$ROOT/artifacts/r5-linkage-lto/assertions.csv" \
  >>"$OUT/fix1-linkage-inline-parity.csv"
awk -F, 'NR > 1 {
  printf "parity,%s,%s,clang,%s,decision_diff=%s,text_delta=%s,c99if=%s\n",
         $1, $2, $3, $8, $11, $12
}' "$ROOT/artifacts/r5-inline-parity/assertions.csv" \
  >>"$OUT/fix1-linkage-inline-parity.csv"

cp "$ROOT/artifacts/r5-release-matrix/assertions.csv" \
  "$OUT/fix2-release-finalization.csv"
cp "$ROOT/artifacts/r5-gnu-inline-fortify/assertions.csv" \
  "$OUT/fix3-gnu-inline-fortify.csv"
cp "$ROOT/artifacts/r5-unevaluated-matrix/assertions.csv" \
  "$OUT/fix4-runtime-use-matrix.csv"
cp "$ROOT/artifacts/r5-reason-matrix/assertions.csv" \
  "$OUT/fix5-reason-set-native-diagnostics.csv"

printf '%s\n' \
  'area,subject,status,metric,expected,actual,detail' \
  >"$OUT/fix6-query-side-effects-pch.csv"
for compiler in gcc clang; do
  hashes="$ROOT/artifacts/r5-unevaluated-matrix/${compiler}.warning_equivalence.sha256"
  baseline="$(awk 'NR == 1 {print $1}' "$hashes")"
  warning="$(awk 'NR == 2 {print $1}' "$hashes")"
  status=pass
  [ "$baseline" = "$warning" ] || status=fail
  printf 'warning_equivalence,%s,%s,sha256_equal,%s,%s,pure_W_object_vs_baseline\n' \
    "$compiler" "$status" "$baseline" "$warning" \
    >>"$OUT/fix6-query-side-effects-pch.csv"
done
awk -F, 'NR > 1 {
  printf "pch_build_log,%s,%s,pch_invocations,0,%s,compiler_commands=%s\n",
         $1, $6, $4, $3
}' "$ROOT/artifacts/r5-pch-inventory/build-log-inventory.csv" \
  >>"$OUT/fix6-query-side-effects-pch.csv"

spec_files="$(awk -F': ' '$1 == "packaging_files_scanned" {print $2}' \
  "$ROOT/artifacts/r5-pch-inventory/summary.txt")"
spec_hits="$(awk -F': ' '$1 == "packaging_pch_references" {print $2}' \
  "$ROOT/artifacts/r5-pch-inventory/summary.txt")"
status=pass
[ "$spec_hits" -eq 0 ] || status=observed
printf 'pch_packaging,gcc+llvm,%s,pch_references,0,%s,packaging_files=%s\n' \
  "$status" "$spec_hits" "$spec_files" \
  >>"$OUT/fix6-query-side-effects-pch.csv"

if rg -q ',fail,' "$OUT"/*.csv; then
  exit 1
fi
