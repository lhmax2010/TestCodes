#!/usr/bin/env bash
# Ported from docs/llvm_optimize_docs/verification/r7/scripts/run_r4_attribute_matrix.sh
# 移植映射（详见 tests/README.md）：
#   ARM→x86_64 原生：去掉 clang 的 --target=armv7l-tizen-linux-gnueabi/--sysroot，
#     去掉 INSTALL 的 PATH/LD_LIBRARY_PATH 导出（wrapper 自包含）。
#   环境变量接口保留：GCC/CLANG/COMPILERS 默认指向 tests/wrappers/；
#     INSTALL/SYS 仍接受但为 no-op（冻结版交叉编译接口，本环境无 ARM sysroot）。
#   rg → grep -E（宿主无 ripgrep；保留 (grep -oE ... || true)|wc -l 计数写法与
#     负向检查的 vacuous-pass 语义）。
#   cases 由本脚本 heredoc 生成，落 tests/results/r4-attribute-matrix/cases/
#     （冻结版生成在 artifacts/r4-attribute-matrix/cases/；冻结目录只读，布局保持一致）。
# 断言格（14 格）与判定逻辑逐格保留：6×literal visibility + 2×pragma_visibility
#   + 4×weak + clang pragma_weak_landing + mixed explicit_comdat_identity。
# 冻结已知基线：gcc weak_attr 格在冻结记录中为 fail（13/14，known baseline，
#   非新回归；见 artifacts/r4-attribute-matrix/assertions.csv）。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/r4-attribute-matrix"
CASES="$OUT/cases"
INSTALL="${INSTALL:-}"   # no-op：冻结版为 \$ROOT/builds/gcc-r4-install
SYS="${SYS:-}"           # no-op：冻结版为 GBS ARM sysroot
CLANG="${CLANG:-$WS/tests/wrappers/clang.sh}"
GCC="${GCC:-$WS/tests/wrappers/gcc.sh}"
COMPILERS="${COMPILERS:-gcc clang}"

mkdir -p "$OUT" "$CASES"

cc_case() {
  local compiler="$1"
  shift
  if [ "$compiler" = gcc ]; then
    "$GCC" -std=gnu11 -O0 -fno-inline -fPIC "$@"
  else
    "$CLANG" -std=gnu11 -O0 -fno-inline -fPIC "$@"
  fi
}

symbol_count() {
  local pattern="$1" file="$2"
  (grep -oE "$pattern" "$file" || true) | wc -l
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
       ! grep -qE 'f\.c99if' "$stem.r4.sym" &&
       grep -qE 'excluded: visibility' "$stem.r4.log"; then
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
  if grep -qE 'FUNC[[:space:]]+(WEAK|GLOBAL)[[:space:]]+HIDDEN.* f\.c99if$' "$stem.sym" &&
     grep -qE '\[f\.c99if\]' "$stem.groups" &&
     ! grep -qE 'excluded: visibility' "$stem.log"; then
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
       ! grep -qE 'f\.c99if' "$stem.r4.sym" &&
       grep -qE 'excluded: weak' "$stem.r4.log"; then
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

"$CLANG" -std=gnu11 \
  -Xclang -ast-dump -fsyntax-only "$CASES/pragma_weak.c" \
  >"$OUT/clang.pragma_weak.ast" 2>&1
if grep -qE 'WeakAttr.*Implicit' "$OUT/clang.pragma_weak.ast"; then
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

if grep -qE ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
