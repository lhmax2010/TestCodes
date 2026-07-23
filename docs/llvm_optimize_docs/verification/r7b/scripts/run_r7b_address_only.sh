#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
R7="$(dirname "$ROOT")/codex-verification-r7-results-20260723"
OUT="$ROOT/artifacts/address-only"
SOURCE="$OUT/case.c"
GCC="$R7/scripts/gcc-r7-local-wrapper.sh"
CLANG="$R7/scripts/clang-r7-local-wrapper.sh"
TARGET=armv7l-tizen-linux-gnueabi
SYSROOT=/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.armv7l.0
TOOLROOT=/home/linhao/GBS-ROOT-TOOLCHAIN-GCC-R4-20260714/local/BUILD-ROOTS/scratch.x86_64.0
OBJDUMP="$TOOLROOT/usr/bin/$TARGET-objdump"
TOOL_LIB="$TOOLROOT/usr/lib64"

printf '%s\n' \
  'compiler,status,c99if_defs,external_f,address_relocation,excluded_count,reason,detail' \
  >"$OUT/assertions.csv"

compile_case()
{
  local compiler=$1 stem="$OUT/$1"
  if [ "$compiler" = gcc ]; then
    "$GCC" -std=gnu11 -O0 -fno-inline -fPIC \
      -fc99-inline-fallback -Wc99-inline-fallback \
      -c "$SOURCE" -o "$stem.o" >"$stem.compile.log" 2>&1
  else
    "$CLANG" --target="$TARGET" --sysroot="$SYSROOT" -marm \
      -std=gnu11 -O0 -fno-inline -fPIC \
      -fc99-inline-fallback -Wc99-inline-fallback \
      -c "$SOURCE" -o "$stem.o" >"$stem.compile.log" 2>&1
  fi

  readelf -sW "$stem.o" >"$stem.symbols.txt"
  readelf -rW "$stem.o" >"$stem.relocations.txt"
  LD_LIBRARY_PATH="$TOOL_LIB${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    "$OBJDUMP" -dr "$stem.o" >"$stem.disassembly.txt"

  local c99if_defs external_f address_relocation excluded_count reason
  c99if_defs="$(awk '$4 == "FUNC" && $7 != "UND" && $8 == "f.c99if" {n++} END {print n+0}' "$stem.symbols.txt")"
  external_f="$(awk '$7 == "UND" && $8 == "f" {n++} END {print n+0}' "$stem.symbols.txt")"
  address_relocation="$(awk '$NF == "f" {n++} END {print n+0}' "$stem.relocations.txt")"
  excluded_count="$(( $(rg -c 'not emitting C99 inline fallback' "$stem.compile.log" || true) ))"
  reason=none
  rg -q 'excluded: address-taken' "$stem.compile.log" && reason=address-taken

  local status=pass detail=ok
  if [ "$c99if_defs" -ne 0 ] || [ "$external_f" -ne 1 ] ||
     [ "$address_relocation" -lt 1 ] || [ "$excluded_count" -ne 1 ] ||
     [ "$reason" != address-taken ]; then
    status=fail
    detail=address_only_exclusion_mismatch
  fi

  printf '%s,%s,%s,%s,%s,%s,%s,%s\n' \
    "$compiler" "$status" "$c99if_defs" "$external_f" \
    "$address_relocation" "$excluded_count" "$reason" "$detail" \
    >>"$OUT/assertions.csv"
}

compile_case gcc
compile_case clang

if rg -q ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
