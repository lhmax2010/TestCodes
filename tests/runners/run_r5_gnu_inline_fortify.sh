#!/usr/bin/env bash
# Ported from docs/llvm_optimize_docs/verification/r7/scripts/run_r5_gnu_inline_fortify.sh
# 移植映射（详见 tests/README.md）：
#   --target=armv7l-tizen-linux-gnueabi --sysroot=$SYS → 宿主原生 x86_64（glibc 宿主头）；
#   gcc 的 -B"$GCC_BUILD/" 默认不再需要（wrapper 为已安装驱动），GCC_BUILD 非空时仍透传；
#   rg→grep -E。断言格与判定逻辑逐格保留（6 格：2 compiler × 3 case）。
# 环境变量接口保留：CLANG/GCC/GCC_BUILD/COMPILERS/SYS。
#   SYS 语义重定位：原为 ARM sysroot 根（编译 --sysroot 兼 header-evidence 根）；
#   移植版仅作 header-evidence 根——SYS 非空时取 "$SYS/usr/include"，
#   默认取宿主 multiarch 头目录 /usr/include/x86_64-linux-gnu。
# header-evidence.txt 为环境佐证（非断言格），宿主 glibc 版本计数与 ARM sysroot 不同属预期。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/r5-gnu-inline-fortify"
CASES="$OUT/cases"
SYS="${SYS:-}"
CLANG="${CLANG:-$WS/tests/wrappers/clang.sh}"
GCC_BUILD="${GCC_BUILD:-}"
GCC="${GCC:-$WS/tests/wrappers/gcc.sh}"
COMPILERS="${COMPILERS:-gcc clang}"

if [ -n "$SYS" ]; then HEADERROOT="$SYS/usr/include";
else HEADERROOT=/usr/include/x86_64-linux-gnu; fi

gcc_b=()
[ -n "$GCC_BUILD" ] && gcc_b=(-B"$GCC_BUILD/")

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
    "$CLANG" -std=gnu11 -O2 -fc99-inline-fallback -Wc99-inline-fallback \
      "$@" -S -emit-llvm "$source" -o "$output" >"$log" 2>&1
  else
    "$GCC" "${gcc_b[@]}" -std=gnu11 -O2 \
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

    c99if_count="$( (grep -oE '[[:alnum:]_]+\.c99if' "$stem.ir" || true) | sort -u | wc -l)"
    fallback_diags="$( (grep -cE 'C99 inline fallback|fallback external definition' "$stem.log" || true) | awk '{n += $1} END {print n + 0}')"
    fortify_symbols=na
    if [ "$case_name" = fortify ]; then
      fortify_symbols="$( (grep -oE '__memcpy_chk|__sprintf_chk' "$stem.ir" || true) | sort -u | wc -l)"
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
  printf 'sysroot=%s\n' "${SYS:-host-native}"
  printf 'string_fortified_functions=%s\n' \
    "$(grep -cE '^__fortify_function' "$HEADERROOT/bits/string_fortified.h" || true)"
  printf 'stdio2_fortified_functions=%s\n' \
    "$(grep -cE '^__fortify_function' "$HEADERROOT/bits/stdio2.h" || true)"
  printf 'cdefs_gnu_inline_definitions=%s\n' \
    "$(grep -cE '__gnu_inline__' "$HEADERROOT/sys/cdefs.h" || true)"
} >"$OUT/header-evidence.txt"

if grep -qE ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
