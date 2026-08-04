#!/usr/bin/env bash
# Phase 1 评审修复的定向回归（本评测新增，无冻结对应物）：
#   f01_define_then_redecl  —— 定义在前、inline 再声明在后，fallback 不得丢失（review F-01）
#   f02_declare_call_define —— 声明→调用→定义，纯 -W 盘点告警不得丢失（review F-02）
#   r2_gnu89_note           —— gnu89 语义下选项 no-op + 每 TU 一条 note（workorder PR-1#2 R2）
#   f_same_call_arg         —— f(f) 同一调用直呼位+参数位 → address-taken 退出（R9 逐 Use）
# 输出：tests/results/phase1-additions/{cases,*.log,assertions.csv}
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/phase1-additions"
CASES="$OUT/cases"
GCC="$WS/tests/wrappers/gcc.sh"
CLANG="$WS/tests/wrappers/clang.sh"
mkdir -p "$CASES"
printf 'id,compiler,opt,status,diagnostic_evidence,symbol_evidence,detail\n' \
  >"$OUT/assertions.csv"

cat >"$CASES/f01_define_then_redecl.c" <<'EOF'
inline int f(void) { return 1; }
inline int f(void);
int g(void) { return f(); }
EOF

cat >"$CASES/f02_declare_call_define.c" <<'EOF'
inline int f(void);
int g(void) { return f(); }
inline int f(void) { return 1; }
EOF

cat >"$CASES/r2_gnu89_note.c" <<'EOF'
inline int f(void) { return 1; }
int g(void) { return f(); }
EOF

cat >"$CASES/f_same_call_arg.c" <<'EOF'
inline int f(int x, ...) { return x; }
int g(void) { return f(0, f); }
EOF

record() { printf '%s,%s,%s,%s,%s,%s,%s\n' "$@" >>"$OUT/assertions.csv"; }

run_f01() {  # 期望：改写发生（f.c99if WEAK HIDDEN 定义 + audit 告警）
  local compiler=$1 cc=$2
  local stem="$OUT/$compiler.f01.O0"
  "$cc" -std=gnu11 -O0 -fno-inline -fc99-inline-fallback -Wc99-inline-fallback \
    -c "$CASES/f01_define_then_redecl.c" -o "$stem.o" >"$stem.log" 2>&1
  readelf -sW "$stem.o" >"$stem.symbols.txt"
  local diag=fail sym=fail
  grep -qE "emitted a renamed fallback|emitting hidden COMDAT fallback" \
    "$stem.log" && diag=pass
  awk '$4=="FUNC" && $5=="WEAK" && $6=="HIDDEN" && $8=="f.c99if" {f=1}
       END {exit !f}' "$stem.symbols.txt" && sym=pass
  local status=pass
  [ "$diag" = pass ] && [ "$sym" = pass ] || status=fail
  record f01_define_then_redecl "$compiler" O0 "$status" "$diag" "$sym" \
    fallback_survives_late_redecl
}

run_f02() {  # 期望：纯 -W 盘点告警存在（C_DECL_USED 不被定义合并清除）
  local compiler=$1 cc=$2
  local stem="$OUT/$compiler.f02.O0"
  "$cc" -std=gnu11 -O0 -fno-inline -Wc99-inline-fallback \
    -c "$CASES/f02_declare_call_define.c" -o "$stem.o" >"$stem.log" 2>&1
  local diag=fail
  grep -qE "is referenced in this translation unit" "$stem.log" && diag=pass
  local status=fail
  [ "$diag" = pass ] && status=pass
  record f02_declare_call_define "$compiler" O0 "$status" "$diag" na \
    inventory_survives_late_definition
}

run_r2() {  # 期望：gnu89 下恰好一条 note、零改写、无 c99if；c99 对照正常改写
  local compiler=$1 cc=$2
  for mode in gnu89 fgnu89 c99; do
    local stem="$OUT/$compiler.r2.$mode"
    local stdflag="-std=gnu11"
    [ "$mode" = gnu89 ] && stdflag="-std=gnu89"
    [ "$mode" = fgnu89 ] && stdflag="-std=gnu11 -fgnu89-inline"
    "$cc" $stdflag -O0 -fno-inline -fc99-inline-fallback -Wc99-inline-fallback \
      -c "$CASES/r2_gnu89_note.c" -o "$stem.o" >"$stem.log" 2>&1
    readelf -sW "$stem.o" >"$stem.symbols.txt"
    local notes c99if
    notes=$(grep -cE "no-op with GNU89 inline semantics" "$stem.log" || true)
    c99if=$(grep -cE "f\.c99if" "$stem.symbols.txt" || true)
    local status=fail
    if [ "$mode" = c99 ]; then
      [ "$notes" -eq 0 ] && [ "$c99if" -ge 1 ] && status=pass
    else
      [ "$notes" -eq 1 ] && [ "$c99if" -eq 0 ] && status=pass
    fi
    record "r2_gnu89_note" "$compiler" "$mode" "$status" "notes=$notes" \
      "c99if=$c99if" flag_noop_one_note
  done
}

run_same_call_arg() {  # 期望：address-taken 退出、无 c99if、UND f
  local compiler=$1 cc=$2
  local stem="$OUT/$compiler.samecall.O0"
  "$cc" -std=gnu11 -O0 -fno-inline -fc99-inline-fallback -Wc99-inline-fallback \
    -c "$CASES/f_same_call_arg.c" -o "$stem.o" >"$stem.log" 2>&1
  readelf -sW "$stem.o" >"$stem.symbols.txt"
  local diag=fail sym=fail
  grep -qE "excluded: address-taken" "$stem.log" && diag=pass
  awk '$7=="UND" && $8=="f" {u=1} $8=="f.c99if" {c=1}
       END {exit !(u && !c)}' "$stem.symbols.txt" && sym=pass
  local status=pass
  [ "$diag" = pass ] && [ "$sym" = pass ] || status=fail
  record f_same_call_arg "$compiler" O0 "$status" "$diag" "$sym" \
    per_use_callee_vs_argument
}

for pair in "gcc:$GCC" "clang:$CLANG"; do
  compiler=${pair%%:*}; cc=${pair#*:}
  run_f01 "$compiler" "$cc"
  run_f02 "$compiler" "$cc"
  run_r2 "$compiler" "$cc"
  run_same_call_arg "$compiler" "$cc"
done

if grep -qE ',fail,' "$OUT/assertions.csv"; then exit 1; fi
