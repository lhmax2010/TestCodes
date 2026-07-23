#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/artifacts/r5-unevaluated-matrix"
CASES="$OUT/cases"
SYS="${SYS:-/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.armv7l.0}"
TOOLS="${TOOLS:-/home/linhao/GBS-ROOT-TOOLCHAIN-GCC-R4-20260714/local/BUILD-ROOTS/scratch.x86_64.0/usr/bin}"
CLANG="${CLANG:-$ROOT/builds/llvm-r5-build-3/bin/clang}"
GCC_BUILD="${GCC_BUILD:-$ROOT/builds/gcc-r5-build-2/gcc}"
GCC="${GCC:-$GCC_BUILD/xgcc}"
AS="${AS:-$TOOLS/armv7l-tizen-linux-gnueabi-as}"
AS_LIBRARY_PATH="${AS_LIBRARY_PATH:-${TOOLS%/bin}/lib64}"
COMPILERS="${COMPILERS:-gcc clang}"

mkdir -p "$CASES"

cat >"$CASES/sizeof_address.c" <<'EOF'
inline int f(int x) { return x + 1; }
int metadata(void) { return sizeof(&f); }
int call(int x) { return f(x); }
EOF

cat >"$CASES/typeof_expr.c" <<'EOF'
inline int f(int x) { return x + 1; }
__typeof__(f) *typed_function;
int call(int x) { return f(x); }
EOF

cat >"$CASES/generic_selected_call.c" <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { return _Generic(x, int: f(x), default: 0); }
EOF

cat >"$CASES/generic_unselected_address.c" <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) {
  return _Generic(x, int: f(x), default: (int)(long)&f);
}
EOF

cat >"$CASES/generic_default_first_unselected.c" <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) {
  return _Generic(x, default: (int)(long)&f, int: f(x));
}
EOF

cat >"$CASES/constant_false_address.c" <<'EOF'
inline int f(int x) { return x + 1; }
int hidden_address(void) { return 0 ? (int)(long)&f : 0; }
int call(int x) { return f(x); }
EOF

cat >"$CASES/generic_selected_address.c" <<'EOF'
inline int f(int x) { return x + 1; }
long chosen_address(void) {
  return _Generic(1, int: (long)&f, default: 0L);
}
int call(int x) { return f(x); }
EOF

cat >"$CASES/runtime_address.c" <<'EOF'
inline int f(int x) { return x + 1; }
void *address(void) { return (void *)&f; }
int call(int x) { return f(x); }
EOF

compile_case() {
  local compiler="$1" source="$2" object="$3" log="$4"
  shift 4
  if [ "$compiler" = clang ]; then
    "$CLANG" --target=armv7l-tizen-linux-gnueabi --sysroot="$SYS" \
      -std=gnu11 -O0 -fno-inline "$@" -c "$source" -o "$object" \
      >"$log" 2>&1
  else
    "$GCC" -B"$GCC_BUILD/" -std=gnu11 -O0 -fno-inline "$@" \
      -S "$source" -o "$object.s" >"$log" 2>&1
    LD_LIBRARY_PATH="$AS_LIBRARY_PATH${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
      "$AS" "$object.s" -o "$object" >>"$log" 2>&1
  fi
}

count_re() {
  local pattern="$1" file="$2"
  (rg -c "$pattern" "$file" || true) | awk '{n += $1} END {print n + 0}'
}

printf '%s\n' \
  'compiler,case,expected,status,c99if_defs,original_und,audit,excluded,reason,detail' \
  >"$OUT/assertions.csv"

for compiler in $COMPILERS; do
  for case_name in sizeof_address typeof_expr generic_selected_call \
      generic_unselected_address generic_default_first_unselected \
      constant_false_address \
      generic_selected_address runtime_address; do
    expected=rewrite
    case "$case_name" in
      generic_selected_address|runtime_address) expected=exit ;;
    esac
    stem="$OUT/${compiler}.${case_name}"
    if ! compile_case "$compiler" "$CASES/$case_name.c" "$stem.o" \
        "$stem.log" -fc99-inline-fallback -Wc99-inline-fallback; then
      printf '%s,%s,%s,fail,0,0,0,0,none,compile_failed\n' \
        "$compiler" "$case_name" "$expected" >>"$OUT/assertions.csv"
      continue
    fi

    readelf -sW "$stem.o" >"$stem.sym"
    c99if_defs="$(count_re 'FUNC.* f\.c99if$' "$stem.sym")"
    original_und="$(count_re 'UND.* f$' "$stem.sym")"
    audit="$(count_re 'emitting hidden COMDAT fallback definition|emitted a renamed fallback external definition' "$stem.log")"
    excluded="$(count_re 'not emitting C99 inline fallback' "$stem.log")"
    reason=none
    rg -q 'excluded: address-taken' "$stem.log" && reason=address-taken
    status=pass
    detail=ok

    if [ "$expected" = rewrite ]; then
      if [ "$c99if_defs" -ne 1 ] || [ "$original_und" -ne 0 ] || \
         [ "$audit" -ne 1 ] || [ "$excluded" -ne 0 ] || \
         [ "$reason" != none ]; then
        status=fail
        detail=rewrite_mismatch
      fi
    else
      if [ "$c99if_defs" -ne 0 ] || [ "$original_und" -ne 1 ] || \
         [ "$audit" -ne 0 ] || [ "$excluded" -ne 1 ] || \
         [ "$reason" != address-taken ]; then
        status=fail
        detail=exit_mismatch
      fi
    fi

    printf '%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' \
      "$compiler" "$case_name" "$expected" "$status" "$c99if_defs" \
      "$original_und" "$audit" "$excluded" "$reason" "$detail" \
      >>"$OUT/assertions.csv"
  done

  source="$CASES/runtime_address.c"
  baseline="$OUT/${compiler}.warning_equivalence.baseline.o"
  warning="$OUT/${compiler}.warning_equivalence.warning.o"
  compile_case "$compiler" "$source" "$baseline" \
    "$OUT/${compiler}.warning_equivalence.baseline.log"
  compile_case "$compiler" "$source" "$warning" \
    "$OUT/${compiler}.warning_equivalence.warning.log" \
    -Wc99-inline-fallback
  cmp "$baseline" "$warning"
  sha256sum "$baseline" "$warning" \
    >"$OUT/${compiler}.warning_equivalence.sha256"
done

if rg -q ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
