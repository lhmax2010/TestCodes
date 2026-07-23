#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DOCS="$(cd "$ROOT/.." && pwd)"
WORKSPACE="$(cd "$DOCS/.." && pwd)"
OUT="$ROOT/artifacts/r5-pch-inventory"
mkdir -p "$OUT"

count_re() {
  local pattern="$1" file="$2"
  (rg -c -- "$pattern" "$file" || true) | awk '{n += $1} END {print n + 0}'
}

printf '%s\n' \
  'build_log,package,compiler_command_lines,pch_invocations,pch_rate_percent,status' \
  >"$OUT/build-log-inventory.csv"
: >"$OUT/pch-hits.txt"

logs=(
  "$DOCS/codex-verification-r4-results-20260714/logs/gbs-gcc-r4-final.log"
  "$DOCS/codex-verification-r4-results-20260714/logs/gbs-llvm-r4-final.log"
)
for candidate in "$ROOT/logs/gbs-gcc-r5-final.log" \
                 "$ROOT/logs/gbs-llvm-r5-final.log"; do
  [ -f "$candidate" ] && logs+=("$candidate")
done

total_commands=0
total_pch=0
for log in "${logs[@]}"; do
  package=unknown
  case "$(basename "$log")" in
    *gcc*) package=gcc ;;
    *llvm*) package=llvm ;;
  esac
  commands="$(count_re '^\[[ ]*[0-9]+s\].*(^|[ /])(gcc|g\+\+|clang|clang\+\+|[^ ]+-gcc|[^ ]+-g\+\+|[^ ]+-clang)( |$)' "$log")"
  pch="$(count_re '(-x( |=)c-header|-include-pch|-emit-pch| -o [^ ]+\.(gch|pch)( |$)|(^|[ /])[^ ]+\.gch([ /]|$))' "$log")"
  rate="$(awk -v p="$pch" -v c="$commands" 'BEGIN {if (c) printf "%.4f", 100*p/c; else print "0.0000"}')"
  status=pass
  [ "$pch" -eq 0 ] || status=observed
  printf '%s,%s,%s,%s,%s,%s\n' "$(basename "$log")" "$package" \
    "$commands" "$pch" "$rate" "$status" >>"$OUT/build-log-inventory.csv"
  rg -n -- '-x( |=)c-header|-include-pch|-emit-pch| -o [^ ]+\.(gch|pch)( |$)|(^|[ /])[^ ]+\.gch([ /]|$)' \
    "$log" >>"$OUT/pch-hits.txt" || true
  total_commands=$((total_commands + commands))
  total_pch=$((total_pch + pch))
done

spec_files=0
spec_hits=0
: >"$OUT/spec-hits.txt"
while IFS= read -r -d '' spec; do
  spec_files=$((spec_files + 1))
  hits="$(count_re '(-x( |=)c-header|-include-pch|-emit-pch|[^ ]+\.(gch|pch)( |$))' "$spec")"
  spec_hits=$((spec_hits + hits))
  if [ "$hits" -ne 0 ]; then
    rg -n -- '-x( |=)c-header|-include-pch|-emit-pch|[^ ]+\.(gch|pch)( |$)' \
      "$spec" >>"$OUT/spec-hits.txt" || true
  fi
done < <(find "$WORKSPACE/gcc/packaging" "$WORKSPACE/llvm/packaging" \
  -type f \( -name '*.spec' -o -name '*.inc' -o -name '*.conf' \) -print0)

{
  printf 'scope: GCC and LLVM GBS package logs plus packaging specs\n'
  printf 'logs_scanned: %s\n' "${#logs[@]}"
  printf 'compiler_command_lines: %s\n' "$total_commands"
  printf 'explicit_pch_invocations: %s\n' "$total_pch"
  awk -v p="$total_pch" -v c="$total_commands" \
    'BEGIN {printf "pch_usage_rate_percent: %.4f\n", c ? 100*p/c : 0}'
  printf 'packaging_files_scanned: %s\n' "$spec_files"
  printf 'packaging_pch_references: %s\n' "$spec_hits"
  printf 'classification: pch.cc and c-pch.o are implementation objects, not PCH consumption\n'
} >"$OUT/summary.txt"
