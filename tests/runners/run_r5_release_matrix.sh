#!/usr/bin/env bash
# Ported from docs/llvm_optimize_docs/verification/r7/scripts/run_r5_release_matrix.sh
# 移植映射（详见 tests/README.md）：套件断言对象全部为目标无关的 LLVM IR 与诊断文本，
# 仅需 rg→grep -E；编译器路径经 CLANG 环境变量（默认 tests/wrappers/clang.sh）。
# cases 仍由本脚本生成，落 $OUT/cases（对应原 artifacts 内布局）。
# 断言格与判定逻辑逐格保留（8 格：4 case × O0/O2）。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/r5-release-matrix"
CASES="$OUT/cases"
CLANG="${CLANG:-$WS/tests/wrappers/clang.sh}"

mkdir -p "$CASES"

cat >"$CASES/self_recursive.c" <<'EOF'
inline int f(int n) {
  return n > 0 ? n + f(n - 1) : 0;
}
int call(int n) { return f(n); }
EOF

cat >"$CASES/mutual_static.c" <<'EOF'
static int helper(int n);
inline int f(int n) {
  return n > 0 ? helper(n - 1) : 1;
}
static int helper(int n) {
  return n > 0 ? f(n - 1) : 2;
}
int call(int n) { return f(n); }
EOF

cat >"$CASES/late_candidate_user.c" <<'EOF'
inline int a(int n) { return n + 1; }
inline int b(int n) { return a(n) + 2; }
int call(int n) { return b(n); }
EOF

cat >"$CASES/late_address.c" <<'EOF'
inline int f(int n) { return n + 1; }
static int deferred_address_user(int n) {
  int (*fp)(int) = &f;
  return fp(n);
}
int call(int n) { return deferred_address_user(n); }
EOF

printf '%s\n' \
  'case,opt,status,c99if_defs,original_decls,self_or_late_target,diagnostic,detail' \
  >"$OUT/assertions.csv"

count_re() {
  local pattern="$1" file="$2"
  (grep -cE "$pattern" "$file" || true) | awk '{n += $1} END {print n + 0}'
}

for case_name in self_recursive mutual_static late_candidate_user late_address; do
  for opt in O0 O2; do
    stem="$OUT/${case_name}.${opt}"
    status=pass
    detail=ok
    if ! "$CLANG" -std=gnu11 "-$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -S -emit-llvm \
        "$CASES/$case_name.c" -o "$stem.ll" >"$stem.log" 2>&1; then
      printf '%s,%s,fail,0,0,fail,fail,compile_failed\n' \
        "$case_name" "$opt" >>"$OUT/assertions.csv"
      continue
    fi

    c99if_defs="$(count_re '^define .*@[[:alnum:]_]+\.c99if\(' "$stem.ll")"
    original_decls="$(count_re '^declare .*@(f|a|b)\(' "$stem.ll")"
    diagnostic=pass
    target=pass

    case "$case_name" in
      self_recursive)
        [ "$c99if_defs" -eq 1 ] || { status=fail; detail=definition_count; }
        grep -qE 'call .*@f\.c99if\(' "$stem.ll" || target=fail
        grep -qE "emitted a renamed fallback external definition" "$stem.log" || diagnostic=fail
        ;;
      mutual_static)
        [ "$c99if_defs" -eq 1 ] || { status=fail; detail=definition_count; }
        grep -qE 'call .*@f\.c99if\(' "$stem.ll" || target=fail
        grep -qE "emitted a renamed fallback external definition" "$stem.log" || diagnostic=fail
        ;;
      late_candidate_user)
        [ "$c99if_defs" -eq 2 ] || { status=fail; detail=definition_count; }
        grep -qE 'call .*@a\.c99if\(' "$stem.ll" || target=fail
        [ "$(count_re 'emitted a renamed fallback external definition' "$stem.log")" -eq 2 ] || diagnostic=fail
        ;;
      late_address)
        [ "$c99if_defs" -eq 0 ] || { status=fail; detail=unexpected_fallback; }
        grep -qE '@f([,( )]|$)' "$stem.ll" || target=fail
        grep -qE 'excluded: address-taken' "$stem.log" || diagnostic=fail
        ;;
    esac

    if [ "$original_decls" -ne 0 ] && [ "$case_name" != late_address ]; then
      status=fail
      detail=original_undefined_symbol
    fi
    if [ "$target" = fail ] || [ "$diagnostic" = fail ]; then
      status=fail
      [ "$detail" = ok ] && detail=target_or_diagnostic
    fi

    printf '%s,%s,%s,%s,%s,%s,%s,%s\n' \
      "$case_name" "$opt" "$status" "$c99if_defs" "$original_decls" \
      "$target" "$diagnostic" "$detail" >>"$OUT/assertions.csv"
  done
done

if grep -qE ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
