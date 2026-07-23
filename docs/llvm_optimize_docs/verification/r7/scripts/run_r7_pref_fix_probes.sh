#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
R6="$(dirname "$ROOT")/codex-verification-r6-results-20260722"
CASES="$ROOT/artifacts/pre-fix/cases"
OUT="$ROOT/artifacts/pre-fix/results"
GCC="$R6/scripts/gcc-r6-local-wrapper.sh"
CLANG="$R6/scripts/clang-r6-local-wrapper.sh"
TOOLROOT=/home/linhao/GBS-ROOT-TOOLCHAIN-GCC-R4-20260714/local/BUILD-ROOTS/scratch.x86_64.0
ARM_OBJDUMP="$TOOLROOT/usr/bin/armv7l-tizen-linux-gnueabi-objdump"
export LD_LIBRARY_PATH="$TOOLROOT/usr/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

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
    if [ "$compiler" = gcc ]; then
      "$ARM_OBJDUMP" -dr "$object" \
        >"$OUT/$compiler.$case_name.disassembly.txt"
    else
      objdump -dr "$object" >"$OUT/$compiler.$case_name.disassembly.txt"
    fi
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
