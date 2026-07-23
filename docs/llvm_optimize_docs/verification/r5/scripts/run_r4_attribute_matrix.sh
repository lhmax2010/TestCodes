#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/artifacts/r4-attribute-matrix"
CASES="$OUT/cases"
INSTALL="${INSTALL:-$ROOT/builds/gcc-r4-install}"
SYS="${SYS:-/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.armv7l.0}"
CLANG="${CLANG:-/home/linhao/Toolchain/development/MLGO/llvm_optimize_docs/codex-verification-round3-results-20260710/builds/llvm-r3-build/bin/clang}"
GCC="${GCC:-$INSTALL/usr/bin/armv7l-tizen-linux-gnueabi-gcc}"
COMPILERS="${COMPILERS:-gcc clang}"

mkdir -p "$OUT" "$CASES"
export PATH="$INSTALL/usr/bin:$PATH"
export LD_LIBRARY_PATH="$INSTALL/usr/lib64:$INSTALL/usr/lib:${LD_LIBRARY_PATH:-}"

cc_case() {
  local compiler="$1"
  shift
  if [ "$compiler" = gcc ]; then
    "$GCC" -std=gnu11 -O0 -fno-inline -fPIC "$@"
  else
    "$CLANG" --target=armv7l-tizen-linux-gnueabi --sysroot="$SYS" \
      -std=gnu11 -O0 -fno-inline -fPIC "$@"
  fi
}

symbol_count() {
  local pattern="$1" file="$2"
  (rg -o "$pattern" "$file" || true) | wc -l
}

record() {
  printf '%s,%s,%s,%s\n' "$1" "$2" "$3" "$4" >>"$OUT/assertions.csv"
}

printf '%s\n' 'compiler,case,status,detail' >"$OUT/assertions.csv"

for visibility in default protected internal; do
  cat >"$CASES/visibility_${visibility}.c" <<EOF_VIS
__attribute__((visibility("${visibility}"))) inline int f(void) { return 7; }
int call(void) { return f(); }
EOF_VIS
done

cat >"$CASES/pragma_visibility.c" <<'EOF_PRAGMA_VIS'
#pragma GCC visibility push(default)
inline int f(void) { return 7; }
int call(void) { return f(); }
#pragma GCC visibility pop
EOF_PRAGMA_VIS

cat >"$CASES/weak_attr.c" <<'EOF_WEAK_ATTR'
__attribute__((weak)) inline int f(void) { return 7; }
int call(void) { return f(); }
EOF_WEAK_ATTR

cat >"$CASES/pragma_weak.c" <<'EOF_PRAGMA_WEAK'
#pragma weak f
inline int f(void) { return 7; }
int call(void) { return f(); }
EOF_PRAGMA_WEAK

cat >"$CASES/pure_call.c" <<'EOF_PURE'
inline int f(void) { return 7; }
int call(void) { return f(); }
EOF_PURE

for compiler in $COMPILERS; do
  for visibility in default protected internal; do
    stem="$OUT/${compiler}.visibility_${visibility}"
    cc_case "$compiler" -c "$CASES/visibility_${visibility}.c" \
      -o "$stem.baseline.o" >"$stem.baseline.log" 2>&1
    cc_case "$compiler" -fc99-inline-fallback -Wc99-inline-fallback \
      -c "$CASES/visibility_${visibility}.c" -o "$stem.r4.o" \
      >"$stem.r4.log" 2>&1
    readelf -s -W "$stem.baseline.o" >"$stem.baseline.sym"
    readelf -s -W "$stem.r4.o" >"$stem.r4.sym"
    if cmp -s "$stem.baseline.o" "$stem.r4.o" &&
       ! rg -q 'f\.c99if' "$stem.r4.sym" &&
       rg -q 'excluded: visibility' "$stem.r4.log"; then
      record "$compiler" "literal_visibility_${visibility}" pass \
        'byte-identical-to-baseline; no fallback; visibility exclusion warning'
    else
      record "$compiler" "literal_visibility_${visibility}" fail \
        'literal visibility did not preserve baseline shape'
    fi
  done

  stem="$OUT/${compiler}.pragma_visibility"
  cc_case "$compiler" -fc99-inline-fallback -Wc99-inline-fallback \
    -c "$CASES/pragma_visibility.c" -o "$stem.o" >"$stem.log" 2>&1
  readelf -s -W "$stem.o" >"$stem.sym"
  readelf -g -W "$stem.o" >"$stem.groups"
  if rg -q 'FUNC[[:space:]]+(WEAK|GLOBAL)[[:space:]]+HIDDEN.* f\.c99if$' "$stem.sym" &&
     rg -q '\[f\.c99if\]' "$stem.groups" &&
     ! rg -q 'excluded: visibility' "$stem.log"; then
    record "$compiler" pragma_visibility_default pass \
      'implicit pragma visibility still emits hidden f.c99if COMDAT'
  else
    record "$compiler" pragma_visibility_default fail \
      'pragma visibility was treated as literal visibility or not hidden'
  fi

  for weak_case in weak_attr pragma_weak; do
    stem="$OUT/${compiler}.${weak_case}"
    cc_case "$compiler" -c "$CASES/${weak_case}.c" -o "$stem.baseline.o" \
      >"$stem.baseline.log" 2>&1
    cc_case "$compiler" -fc99-inline-fallback -Wc99-inline-fallback \
      -c "$CASES/${weak_case}.c" -o "$stem.r4.o" >"$stem.r4.log" 2>&1
    readelf -s -W "$stem.r4.o" >"$stem.r4.sym"
    if cmp -s "$stem.baseline.o" "$stem.r4.o" &&
       ! rg -q 'f\.c99if' "$stem.r4.sym" &&
       rg -q 'excluded: weak' "$stem.r4.log"; then
      record "$compiler" "$weak_case" pass \
        'byte-identical-to-baseline; no fallback; weak exclusion warning'
    else
      record "$compiler" "$weak_case" fail \
        'weak source did not preserve baseline shape'
    fi
  done

  stem="$OUT/${compiler}.pure_call"
  cc_case "$compiler" -fc99-inline-fallback -c "$CASES/pure_call.c" \
    -o "$stem.o" >"$stem.log" 2>&1
  readelf -s -W "$stem.o" >"$stem.sym"
  readelf -g -W "$stem.o" >"$stem.groups"
  {
    awk '$NF == "f.c99if" { print "symbol=" $NF }' "$stem.sym" | sort -u
    awk '/COMDAT group section/ && /\[f\.c99if\]/ { print "group=f.c99if" }' \
      "$stem.groups" | sort -u
  } >"$stem.identity"
done

"$CLANG" --target=armv7l-tizen-linux-gnueabi --sysroot="$SYS" -std=gnu11 \
  -Xclang -ast-dump -fsyntax-only "$CASES/pragma_weak.c" \
  >"$OUT/clang.pragma_weak.ast" 2>&1
if rg -q 'WeakAttr.*Implicit' "$OUT/clang.pragma_weak.ast"; then
  record clang pragma_weak_landing pass \
    'pragma weak lands as an implicit WeakAttr before TU-final classification'
else
  record clang pragma_weak_landing fail 'implicit WeakAttr missing from AST'
fi

if [ "$COMPILERS" = "gcc clang" ]; then
  if diff -u "$OUT/gcc.pure_call.identity" "$OUT/clang.pure_call.identity" \
      >"$OUT/comdat_identity.diff"; then
    record mixed explicit_comdat_identity pass \
      'GCC and Clang symbol/group keys are byte-identical f.c99if'
  else
    record mixed explicit_comdat_identity fail 'symbol/group keys differ'
  fi
fi

if rg -q ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
