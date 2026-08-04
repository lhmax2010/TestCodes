#!/usr/bin/env bash
# Ported from docs/llvm_optimize_docs/verification/r7/scripts/run_r5_inline_parity.sh
# 移植映射（详见 tests/README.md）：
#   BUILTINS 指向本工作区 llvm/compiler-rt/lib/builtins（只读，同源文件）；
#   CLANG 环境变量接口保留，默认值改为 tests/wrappers/clang.sh；
#   原 runner 本就不带 --target/--sysroot，宿主原生编译语义一致；
#   rg → grep -E（-c/-q 语义等价）；输出落 tests/results/r5-inline-parity。
# 断言格（3 源 × 2 opt = 6 格）与判定逻辑
# （decision_diff==0 && text_delta==0 && c99if_on==0）逐格保留。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/r5-inline-parity"
CLANG="${CLANG:-$WS/tests/wrappers/clang.sh}"
BUILTINS="$WS/llvm/compiler-rt/lib/builtins"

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
  (grep -cE "$pattern" "$file" || true) | awk '{n += $1} END {print n + 0}'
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

if grep -qE ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
