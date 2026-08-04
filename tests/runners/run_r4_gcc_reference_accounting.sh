#!/usr/bin/env bash
# Ported from docs/llvm_optimize_docs/verification/r7/scripts/run_r4_gcc_reference_accounting.sh
# 移植映射（详见 tests/README.md）：
#   ARM→x86_64 原生：GCC 默认指向 tests/wrappers/gcc.sh（宿主 x86_64 原生），
#     去掉 INSTALL 的 PATH/LD_LIBRARY_PATH 导出（wrapper 自包含）。
#   环境变量接口保留：GCC 可覆盖；INSTALL 仍接受但为 no-op（冻结版交叉接口）。
#   rg → grep -E。'f\.c99if$' 与 'UND f$' 为 readelf -sW 行尾匹配，
#     与目标架构无关，逐字保留。
#   cases 由本脚本 heredoc 生成，落 tests/results/r4-gcc-reference-accounting/cases/。
# 断言格（4 格，仅 gcc）与判定逻辑逐格保留。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/r4-gcc-reference-accounting"
CASES="$OUT/cases"
INSTALL="${INSTALL:-}"   # no-op：冻结版为 \$ROOT/builds/gcc-r4-install
GCC="${GCC:-$WS/tests/wrappers/gcc.sh}"

mkdir -p "$OUT" "$CASES"

cat >"$CASES/plain_direct.c" <<'EOF'
inline int f(void) { return 7; }
int g(void) { return f(); }
EOF

cat >"$CASES/parenthesized_direct.c" <<'EOF'
inline int f(void) { return 7; }
int g(void) { return (f)(); }
EOF

cat >"$CASES/explicit_address.c" <<'EOF'
inline int f(void) { return 7; }
void *g(void) { return (void *)&f; }
EOF

cat >"$CASES/global_initializer.c" <<'EOF'
inline int f(void) { return 7; }
void *volatile p = (void *)&f;
int g(void) { return p != 0; }
EOF

printf '%s\n' 'case,status,fallback_symbol,external_f,address_warning' \
  >"$OUT/assertions.csv"

overall=0
for name in plain_direct parenthesized_direct explicit_address global_initializer; do
  source="$CASES/$name.c"
  object="$OUT/$name.o"
  log="$OUT/$name.log"
  sym="$OUT/$name.sym"

  "$GCC" -std=gnu11 -O0 -fno-inline -fPIC -fc99-inline-fallback \
    -Wc99-inline-fallback -c "$source" -o "$object" >"$log" 2>&1
  readelf -s -W "$object" >"$sym"

  fallback=no
  external=no
  warning=no
  grep -qE 'f\.c99if$' "$sym" && fallback=yes
  grep -qE 'UND f$' "$sym" && external=yes
  grep -qE 'excluded: address-taken' "$log" && warning=yes

  status=pass
  case "$name" in
    plain_direct|parenthesized_direct)
      [ "$fallback" = yes ] && [ "$external" = no ] && [ "$warning" = no ] || status=fail
      ;;
    explicit_address|global_initializer)
      [ "$fallback" = no ] && [ "$external" = yes ] && [ "$warning" = yes ] || status=fail
      ;;
  esac

  printf '%s,%s,%s,%s,%s\n' "$name" "$status" "$fallback" "$external" "$warning" \
    >>"$OUT/assertions.csv"
  [ "$status" = pass ] || overall=1
done

exit "$overall"
