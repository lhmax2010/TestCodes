#!/usr/bin/env bash
# Ported from docs/llvm_optimize_docs/verification/r7/scripts/run_r5_unevaluated_matrix.sh
# 移植映射（详见 tests/README.md）：
#   - clang 去掉 --target=armv7l-tizen-linux-gnueabi --sysroot=<GBS>，宿主原生 x86_64 编译；
#   - gcc 原走 `-S + 交叉 as` 两阶段（为指定 GBS 汇编器）；宿主由 gcc 驱动单阶段直接
#     生成目标文件（宿主 as 语义相同）。GCC_BUILD 设置时仍透传 -B；AS 显式设置时仍走
#     原两阶段路径（含 AS_LIBRARY_PATH），接口完整保留；
#   - GCC/CLANG 默认值改为 tests/wrappers/{gcc,clang}.sh；COMPILERS/SYS/TOOLS 接口保留
#     （SYS/TOOLS 为交叉残留，宿主默认不使用）；
#   - rg → grep -E（宿主无 ripgrep）：rg -c → grep -cE，rg -q → grep -qE；
#   - 输出根目录 artifacts/r5-unevaluated-matrix → tests/results/r5-unevaluated-matrix
#     （cases 仍由本 runner 按原 heredoc 生成在 \$OUT/cases 下）；
#   - 16 格断言（8 cases × 2 compilers）与 rewrite/exit 判定逻辑逐格保留；
#     warning_equivalence 的 cmp 字节等同硬检查保留（失败即中止，同原 runner set -e 语义）。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/r5-unevaluated-matrix"
CASES="$OUT/cases"
SYS="${SYS:-}"                              # 交叉 sysroot 接口保留；宿主原生编译不使用
TOOLS="${TOOLS:-}"                          # 交叉 binutils 前缀接口保留；宿主默认不使用
CLANG="${CLANG:-$WS/tests/wrappers/clang.sh}"
GCC_BUILD="${GCC_BUILD:-}"                  # 设置时按原语义透传 -B"$GCC_BUILD/"
GCC="${GCC:-$WS/tests/wrappers/gcc.sh}"
AS="${AS:-}"                                # 显式设置时走原 -S+as 两阶段路径
AS_LIBRARY_PATH="${AS_LIBRARY_PATH:-}"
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
    "$CLANG" -std=gnu11 -O0 -fno-inline "$@" -c "$source" -o "$object" \
      >"$log" 2>&1
  else
    if [ -n "$AS" ]; then
      # 原 runner 两阶段路径（仅当显式指定 AS 时；宿主默认走下方单阶段）
      "$GCC" ${GCC_BUILD:+-B"$GCC_BUILD/"} -std=gnu11 -O0 -fno-inline "$@" \
        -S "$source" -o "$object.s" >"$log" 2>&1 &&
      LD_LIBRARY_PATH="$AS_LIBRARY_PATH${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
        "$AS" "$object.s" -o "$object" >>"$log" 2>&1
    else
      "$GCC" ${GCC_BUILD:+-B"$GCC_BUILD/"} -std=gnu11 -O0 -fno-inline "$@" \
        -c "$source" -o "$object" >"$log" 2>&1
    fi
  fi
}

count_re() {
  local pattern="$1" file="$2"
  (grep -cE "$pattern" "$file" || true) | awk '{n += $1} END {print n + 0}'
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
    grep -qE 'excluded: address-taken' "$stem.log" && reason=address-taken || true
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
  cmp "$baseline" "$warning" \
    >"$OUT/${compiler}.warning_equivalence.cmp.log" 2>&1
  sha256sum "$baseline" "$warning" \
    >"$OUT/${compiler}.warning_equivalence.sha256"
done

if grep -qE ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
