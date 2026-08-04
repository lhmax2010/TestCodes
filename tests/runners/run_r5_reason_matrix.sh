#!/usr/bin/env bash
# Ported from docs/llvm_optimize_docs/verification/r7/scripts/run_r5_reason_matrix.sh
# 移植映射（详见 tests/README.md）：
#   ARM→x86_64 原生：去掉 clang 的 --target=armv7l-tizen-linux-gnueabi/--sysroot，
#     去掉 gcc 的 -B"$GCC_BUILD/" 前缀（冻结版用 GCC_BUILD/xgcc 自举编译）。
#   环境变量接口保留：GCC/CLANG/COMPILERS 默认指向 tests/wrappers/；
#     SYS/GCC_BUILD 仍接受但为 no-op（冻结版交叉/自举接口）。
#   rg → grep -E（含 rg -qi → grep -qiE；(grep -oE ... || true)|sort -u|wc -l 计数）。
#   clang 路径输出为 LLVM IR（-S -emit-llvm），gcc 路径输出为汇编（-S），
#     均沿用冻结版命名 *.ir 以保持产物布局一致；c99if_count 为纯文本符号计数，
#     与 IR/汇编格式无关，语义保持。
#   cases 由本脚本 heredoc 生成，落 tests/results/r5-reason-matrix/cases/。
# 断言格（6 格：2 编译器 × 3 case）与判定逻辑逐格保留。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/r5-reason-matrix"
CASES="$OUT/cases"
SYS="${SYS:-}"           # no-op：冻结版为 GBS ARM sysroot
CLANG="${CLANG:-$WS/tests/wrappers/clang.sh}"
GCC_BUILD="${GCC_BUILD:-}"   # no-op：冻结版为 \$ROOT/builds/gcc-r5-build-2/gcc
GCC="${GCC:-$WS/tests/wrappers/gcc.sh}"
COMPILERS="${COMPILERS:-gcc clang}"

mkdir -p "$OUT" "$CASES"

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
    "$CLANG" -std=gnu11 -O0 -fno-inline -fc99-inline-fallback \
      -Wc99-inline-fallback -Wstatic-in-inline -S -emit-llvm \
      "$source" -o "$output" \
      >"$log" 2>&1
  else
    "$GCC" -std=gnu11 -O0 -fno-inline \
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
        if ! grep -qiE "static (function|variable).*is used in an inline function|state.*static.*inline function" "$stem.log"; then
          native=fail
        fi
        ;;
      used_r7b)
        expected=used
        native=pass
        if ! grep -qiE "non-constant static local variable in inline function|local_state.*static.*inline function" "$stem.log"; then
          native=fail
        fi
        ;;
    esac

    if grep -qE "excluded: $expected" "$stem.log"; then
      reason_set="${expected//,/+}"
    else
      status=fail
      detail=reason_set_mismatch
    fi
    c99if_count="$( (grep -oE '[[:alnum:]_]+\.c99if' "$stem.ir" || true) | sort -u | wc -l)"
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

if grep -qE ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
