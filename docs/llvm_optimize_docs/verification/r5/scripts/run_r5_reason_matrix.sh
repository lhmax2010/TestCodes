#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/artifacts/r5-reason-matrix"
CASES="$OUT/cases"
SYS="${SYS:-/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.armv7l.0}"
CLANG="${CLANG:-$ROOT/builds/llvm-r5-build-3/bin/clang}"
GCC_BUILD="${GCC_BUILD:-$ROOT/builds/gcc-r5-build-2/gcc}"
GCC="${GCC:-$GCC_BUILD/xgcc}"
COMPILERS="${COMPILERS:-gcc clang}"

mkdir -p "$CASES"

cat >"$CASES/weak_address.c" <<'EOF'
#pragma weak f
inline int f(int x) { return x + 1; }
void *address(void) { return (void *)&f; }
int call(int x) { return f(x); }
EOF

cat >"$CASES/visibility_r6.c" <<'EOF'
static int state = 3;
__attribute__((visibility("default")))
inline int f(int x) { return x + state; }
int call(int x) { return f(x); }
EOF

cat >"$CASES/used_r7b.c" <<'EOF'
__attribute__((used))
inline int f(int x) {
  static int local_state;
  return x + ++local_state;
}
int call(int x) { return f(x); }
EOF

compile_case() {
  local compiler="$1" source="$2" output="$3" log="$4"
  if [ "$compiler" = clang ]; then
    "$CLANG" --target=armv7l-tizen-linux-gnueabi --sysroot="$SYS" \
      -std=gnu11 -O0 -fno-inline -fc99-inline-fallback \
      -Wc99-inline-fallback -Wstatic-in-inline -S -emit-llvm \
      "$source" -o "$output" \
      >"$log" 2>&1
  else
    "$GCC" -B"$GCC_BUILD/" -std=gnu11 -O0 -fno-inline \
      -fc99-inline-fallback -Wc99-inline-fallback -S "$source" \
      -o "$output" >"$log" 2>&1
  fi
}

printf '%s\n' \
  'compiler,case,status,reason_set,c99if_count,native_diagnostic,detail' \
  >"$OUT/assertions.csv"

for compiler in $COMPILERS; do
  for case_name in weak_address visibility_r6 used_r7b; do
    stem="$OUT/${compiler}.${case_name}"
    status=pass
    detail=ok
    if ! compile_case "$compiler" "$CASES/$case_name.c" "$stem.ir" \
        "$stem.log"; then
      printf '%s,%s,fail,none,0,fail,compile_failed\n' \
        "$compiler" "$case_name" >>"$OUT/assertions.csv"
      continue
    fi

    reason_set=none
    native=na
    case "$case_name" in
      weak_address)
        expected='weak,address-taken'
        ;;
      visibility_r6)
        expected=visibility
        native=pass
        if ! rg -qi "static (function|variable).*is used in an inline function|state.*static.*inline function" "$stem.log"; then
          native=fail
        fi
        ;;
      used_r7b)
        expected=used
        native=pass
        if ! rg -qi "non-constant static local variable in inline function|local_state.*static.*inline function" "$stem.log"; then
          native=fail
        fi
        ;;
    esac

    if rg -q "excluded: $expected" "$stem.log"; then
      reason_set="${expected//,/+}"
    else
      status=fail
      detail=reason_set_mismatch
    fi
    c99if_count="$( (rg -o '[[:alnum:]_]+\.c99if' "$stem.ir" || true) | sort -u | wc -l)"
    if [ "$c99if_count" -ne 0 ]; then
      status=fail
      detail=unexpected_fallback
    fi
    if [ "$native" = fail ]; then
      status=fail
      detail=missing_native_diagnostic
    fi

    printf '%s,%s,%s,%s,%s,%s,%s\n' \
      "$compiler" "$case_name" "$status" "$reason_set" \
      "$c99if_count" "$native" "$detail" >>"$OUT/assertions.csv"
  done
done

if rg -q ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
