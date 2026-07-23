#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/artifacts/r5-inline-parity"
CLANG="${CLANG:-$ROOT/builds/llvm-r5-build-3/bin/clang}"
BUILTINS="$ROOT/worktrees/llvm-r5-spike/compiler-rt/lib/builtins"

mkdir -p "$OUT"
printf '%s\n' \
  'source,opt,status,off_inline,off_missed,on_inline,on_missed,decision_diff,text_off,text_on,text_delta,c99if_on' \
  >"$OUT/assertions.csv"

normalize_remarks() {
  sed -n 's/^.*remark: /remark: /p' "$1" | sort
}

text_size() {
  size -A "$1" | awk '$1 == ".text" {print $2 + 0}'
}

count_kind() {
  local pattern="$1" file="$2"
  (rg -c "$pattern" "$file" || true) | awk '{n += $1} END {print n + 0}'
}

for source in extendsfdf2.c extendhfsf2.c truncdfsf2.c; do
  for opt in O2 Os; do
    for state in off on; do
      stem="$OUT/${source%.c}.$opt.$state"
      flags=()
      if [ "$state" = on ]; then
        flags=(-fc99-inline-fallback)
      fi
      "$CLANG" -std=gnu11 "-$opt" "${flags[@]}" \
        -Rpass=inline -Rpass-missed=inline -c "$BUILTINS/$source" \
        -o "$stem.o" >"$stem.stdout" 2>"$stem.log"
      normalize_remarks "$stem.log" >"$stem.remarks"
      readelf -Ws "$stem.o" >"$stem.symbols"
    done

    off="$OUT/${source%.c}.$opt.off"
    on="$OUT/${source%.c}.$opt.on"
    off_inline="$(count_kind '\[-Rpass=inline\]' "$off.log")"
    off_missed="$(count_kind '\[-Rpass-missed=inline\]' "$off.log")"
    on_inline="$(count_kind '\[-Rpass=inline\]' "$on.log")"
    on_missed="$(count_kind '\[-Rpass-missed=inline\]' "$on.log")"
    decision_diff="$(diff -U0 "$off.remarks" "$on.remarks" | \
      awk '/^[+-]remark:/ {n++} END {print n + 0}')"
    text_off="$(text_size "$off.o")"
    text_on="$(text_size "$on.o")"
    text_delta=$((text_on - text_off))
    c99if_on="$(awk '$8 ~ /\.c99if$/ {n++} END {print n + 0}' "$on.symbols")"
    status=pass
    if [ "$decision_diff" -ne 0 ] || [ "$text_delta" -ne 0 ] || \
       [ "$c99if_on" -ne 0 ]; then
      status=fail
    fi
    printf '%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' \
      "$source" "$opt" "$status" "$off_inline" "$off_missed" \
      "$on_inline" "$on_missed" "$decision_diff" "$text_off" \
      "$text_on" "$text_delta" "$c99if_on" >>"$OUT/assertions.csv"
  done
done

{
  printf 'corpus: compiler-rt production sources\n'
  printf 'source_root: %s\n' "$BUILTINS"
  printf 'files: extendsfdf2.c extendhfsf2.c truncdfsf2.c\n'
  printf 'header_inline_implementations: fp_extend_impl.inc fp_trunc_impl.inc\n'
  printf 'note: full libtpl-egl source was not present in the restored workspace\n'
} >"$OUT/corpus.txt"

if rg -q ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
