#!/usr/bin/env bash
# Ported from docs/llvm_optimize_docs/verification/r7/scripts/run_r7_pref_fix_probes.sh
# 移植映射（详见 tests/README.md）：
#   ARM→x86_64 原生；gcc 格反汇编由交叉 ARM_OBJDUMP 改为宿主 objdump
#   （原 runner 中 clang 格本就用宿主 objdump，现两格统一）；
#   R6 wrapper 脚本→tests/wrappers/{gcc,clang}.sh；TOOLROOT/LD_LIBRARY_PATH 删除；
#   cases 取 tests/fixtures（与冻结 artifacts/pre-fix/cases 逐字一致，已 cmp 校验）；
#   输出由 artifacts/pre-fix/results 改落 tests/results/r7-pref-fix-probes。
# 本套件为探针（compile/symbol/reloc/disasm 原始证据 + compile_exit 记录），
# 原 runner 无 pass/fail 门禁，移植版同样不设；格数（12 cases×2 compilers
# + gcc generic_duplicate -fdump-tree-original + 2×sizeof_warning warning-only）保留。
# GCC/CLANG 保留环境变量接口，默认指向 tests/wrappers。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
CASES="$WS/tests/fixtures"
OUT="$WS/tests/results/r7-pref-fix-probes"
GCC="${GCC:-$WS/tests/wrappers/gcc.sh}"
CLANG="${CLANG:-$WS/tests/wrappers/clang.sh}"

mkdir -p "$OUT"
: >"$OUT/commands-and-status.txt"

compile_case()
{
  local compiler=$1
  local cc=$2
  local case_name=$3
  local extra=${4:-}
  local object="$OUT/$compiler.$case_name.o"
  local log="$OUT/$compiler.$case_name.compile.log"

  printf '%s -std=gnu11 -O0 -fno-inline -fc99-inline-fallback -Wc99-inline-fallback %s -c %s -o %s\n' \
    "$cc" "$extra" "$CASES/$case_name.c" "$object" \
    >>"$OUT/commands-and-status.txt"
  set +e
  # shellcheck disable=SC2086
  "$cc" -std=gnu11 -O0 -fno-inline -fc99-inline-fallback \
    -Wc99-inline-fallback $extra -c "$CASES/$case_name.c" -o "$object" \
    >"$log" 2>&1
  local rc=$?
  set -e
  printf '%s.%s compile_exit=%s\n' "$compiler" "$case_name" "$rc" \
    >>"$OUT/commands-and-status.txt"
  if [ "$rc" -eq 0 ]; then
    readelf -Ws "$object" >"$OUT/$compiler.$case_name.symbols.txt"
    readelf -Wr "$object" >"$OUT/$compiler.$case_name.relocations.txt"
    objdump -dr "$object" >"$OUT/$compiler.$case_name.disassembly.txt"
  fi
}

cases=(
  direct_call_argument
  generic_duplicate
  unreferenced
  main_plain
  main_recursive
  order_before
  order_after
  order_extern_before
  asm_collision
  constructor_address
  vla_conditional_false
  vla_choose_false
)

for case_name in "${cases[@]}"; do
  compile_case gcc "$GCC" "$case_name"
  compile_case clang "$CLANG" "$case_name"
done

compile_case gcc "$GCC" generic_duplicate "-fdump-tree-original"

for compiler in gcc clang; do
  if [ "$compiler" = gcc ]; then
    cc=$GCC
  else
    cc=$CLANG
  fi
  log="$OUT/$compiler.sizeof_warning.warning-only.log"
  object="$OUT/$compiler.sizeof_warning.warning-only.o"
  printf '%s -std=gnu11 -O0 -Wc99-inline-fallback -c %s -o %s\n' \
    "$cc" "$CASES/sizeof_warning.c" "$object" \
    >>"$OUT/commands-and-status.txt"
  set +e
  "$cc" -std=gnu11 -O0 -Wc99-inline-fallback \
    -c "$CASES/sizeof_warning.c" -o "$object" >"$log" 2>&1
  rc=$?
  set -e
  printf '%s.sizeof_warning.warning-only compile_exit=%s\n' \
    "$compiler" "$rc" >>"$OUT/commands-and-status.txt"
  if [ "$rc" -eq 0 ]; then
    readelf -Ws "$object" \
      >"$OUT/$compiler.sizeof_warning.warning-only.symbols.txt"
    readelf -Wr "$object" \
      >"$OUT/$compiler.sizeof_warning.warning-only.relocations.txt"
  fi
done

find "$OUT" -maxdepth 1 -type f -name '*original*' -print \
  >"$OUT/gcc.generic_duplicate.dump-files.txt"
