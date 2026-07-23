#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/artifacts/r5-gnu-inline-fortify"
CASES="$OUT/cases"
SYS="${SYS:-/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.armv7l.0}"
CLANG="${CLANG:-$ROOT/builds/llvm-r5-build-3/bin/clang}"
GCC_BUILD="${GCC_BUILD:-$ROOT/builds/gcc-r5-build-2/gcc}"
GCC="${GCC:-$GCC_BUILD/xgcc}"
COMPILERS="${COMPILERS:-gcc clang}"

mkdir -p "$CASES"

cat >"$CASES/gnu_inline_plain.c" <<'EOF'
__attribute__((__gnu_inline__)) inline int f(int x) { return x + 1; }
int call(int x) { return f(x); }
EOF

cat >"$CASES/gnu_inline_extern.c" <<'EOF'
extern __inline __attribute__((__gnu_inline__))
int f(int x) { return x + 1; }
int call(int x) { return f(x); }
EOF

cat >"$CASES/fortify.c" <<'EOF'
#include <stdio.h>
#include <string.h>

int fortified_copy_and_format(char *out, const char *in, unsigned long n) {
  char local[64];
  if (n > sizeof(local) - 1)
    n = sizeof(local) - 1;
  memcpy(local, in, n);
  local[n] = 0;
  return sprintf(out, "%s", local);
}
EOF

compile_case() {
  local compiler="$1" source="$2" output="$3" log="$4"
  shift 4
  if [ "$compiler" = clang ]; then
    "$CLANG" --target=armv7l-tizen-linux-gnueabi --sysroot="$SYS" \
      -std=gnu11 -O2 -fc99-inline-fallback -Wc99-inline-fallback \
      "$@" -S -emit-llvm "$source" -o "$output" >"$log" 2>&1
  else
    "$GCC" -B"$GCC_BUILD/" --sysroot="$SYS" -std=gnu11 -O2 \
      -fc99-inline-fallback -Wc99-inline-fallback "$@" -S "$source" \
      -o "$output" >"$log" 2>&1
  fi
}

printf '%s\n' \
  'compiler,case,status,c99if_count,fallback_diagnostics,fortify_symbols,detail' \
  >"$OUT/assertions.csv"

for compiler in $COMPILERS; do
  for case_name in gnu_inline_plain gnu_inline_extern fortify; do
    stem="$OUT/${compiler}.${case_name}"
    extra=()
    [ "$case_name" = fortify ] && extra=(-D_FORTIFY_SOURCE=2)
    status=pass
    detail=ok
    if ! compile_case "$compiler" "$CASES/$case_name.c" "$stem.ir" \
        "$stem.log" "${extra[@]}"; then
      printf '%s,%s,fail,0,0,0,compile_failed\n' \
        "$compiler" "$case_name" >>"$OUT/assertions.csv"
      continue
    fi

    c99if_count="$( (rg -o '[[:alnum:]_]+\.c99if' "$stem.ir" || true) | sort -u | wc -l)"
    fallback_diags="$( (rg -c 'C99 inline fallback|fallback external definition' "$stem.log" || true) | awk '{n += $1} END {print n + 0}')"
    fortify_symbols=na
    if [ "$case_name" = fortify ]; then
      fortify_symbols="$( (rg -o '__memcpy_chk|__sprintf_chk' "$stem.ir" || true) | sort -u | wc -l)"
    fi
    if [ "$c99if_count" -ne 0 ] || [ "$fallback_diags" -ne 0 ]; then
      status=fail
      detail=gnu_inline_carveout_mismatch
    fi

    printf '%s,%s,%s,%s,%s,%s,%s\n' \
      "$compiler" "$case_name" "$status" "$c99if_count" \
      "$fallback_diags" "$fortify_symbols" "$detail" \
      >>"$OUT/assertions.csv"
  done
done

{
  printf 'sysroot=%s\n' "$SYS"
  printf 'string_fortified_functions=%s\n' \
    "$(rg -c '^__fortify_function' "$SYS/usr/include/bits/string_fortified.h")"
  printf 'stdio2_fortified_functions=%s\n' \
    "$(rg -c '^__fortify_function' "$SYS/usr/include/bits/stdio2.h")"
  printf 'cdefs_gnu_inline_definitions=%s\n' \
    "$(rg -c '__gnu_inline__' "$SYS/usr/include/sys/cdefs.h")"
} >"$OUT/header-evidence.txt"

if rg -q ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
