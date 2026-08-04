#!/usr/bin/env bash
# 补测轮 2：-O0 自包含链接对照（核心断言）、跨编译器归档反向、PCH 功能探针。
set -uo pipefail
WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
ADV=$WS/tests/results/adversarial
CASES=$ADV/cases; LOGS=$ADV/logs; OBJ=$ADV/obj; EXE=$ADV/run/exe
CLANG=$WS/build/llvm-r6/bin/clang; GCC=$WS/build/gcc-r6/install/bin/gcc
AR=/usr/bin/ar
FACTS=$ADV/facts.csv
mkdir -p "$EXE"

link_run2() {
  local label=$1 cc=$2 uselld=$3; shift 3
  local ccbin; [ "$cc" = clang ] && ccbin=$CLANG || ccbin=$GCC
  local exe=$EXE/$label; rm -f "$exe"
  local lf=(); [ "$uselld" = 1 ] && lf=(-fuse-ld=lld "-B$WS/build/llvm-r6/bin")
  "$ccbin" "${lf[@]}" "$@" -o "$exe" >"$LOGS/$label.link.log" 2>&1
  local lrc=$?; local rrc=- rout=-
  if [ $lrc -eq 0 ]; then "$exe" >"$LOGS/$label.run.log" 2>&1; rrc=$?; rout=$(head -c 200 "$LOGS/$label.run.log" | tr '\n' '|'); fi
  echo "linkrun,$label,$cc,lld=$uselld,link_rc=$lrc,run_rc=$rrc,out=$rout,0,0,$LOGS/$label.link.log" >>"$FACTS"
}

#### A) -O0 自包含对照：base noprov 应失败 / full noprov 应成功并运行正确 ####
# case:main
declare -A M=( [a1_void_discard]=main_g10 [c1_recursion]=main_g10 [j9a_noinline]=main_g10 \
               [j45_variadic]=main_g10 [f1_asm_label]=main_g10 [d3_pragma_vis_hidden]=main_g10 \
               [c2_mutual]=main_g10 )
for c in "${!M[@]}"; do
  m=${M[$c]}
  for cc in clang gcc; do
    ccbin=$CLANG; [ "$cc" = gcc ] && ccbin=$GCC
    $ccbin -std=gnu99 -O0 -c "$ADV/run/$m.c" -o "$OBJ/O0_$m.$cc.o" >/dev/null 2>&1
    for mode in base full; do
      o=$OBJ/${c}.${cc}.-O0.${mode}.o
      [ -f "$o" ] || $ccbin -std=gnu99 -O0 $( [ "$mode" = full ] && echo '-fc99-inline-fallback -Wc99-inline-fallback' ) -c "$CASES/$c.c" -o "$o" >/dev/null 2>&1
      link_run2 "lrO0_${c}.${cc}.${mode}.noprov" "$cc" 0 "$o" "$OBJ/O0_$m.$cc.o"
    done
  done
done

#### B) 跨编译器归档反向：clang 主 TU + gcc 归档成员（-O0） ####
rm -f "$OBJ/i4O0.xg.a"; $AR rcs "$OBJ/i4O0.xg.a" "$OBJ/i4O0_lib.gcc.o"
link_run2 "lr_i4O0cross2.clangmain_gcclib" clang 0 "$OBJ/i4O0_main.clang.o" "$OBJ/i4O0.xg.a"
link_run2 "lr_i4O0cross2.clangmain_gcclib_lld" clang 1 "$OBJ/i4O0_main.clang.o" "$OBJ/i4O0.xg.a"

#### C) PCH 功能探针：flag×PCH 组合的现状（spec：M1/M4 目标为响亮报错） ####
cat > "$OBJ/pch_hdr.h" <<'EOF'
inline int f(int x) { return x + 1; }
EOF
cat > "$OBJ/pch_use.c" <<'EOF'
#include "pch_hdr.h"
int g(int x) { return f(x) * 2; }
EOF
# C.1 clang：带 flag 生成 PCH，再用 PCH 编译 TU（fallback 是否仍生效？）
$CLANG -std=gnu99 -fc99-inline-fallback -x c-header "$OBJ/pch_hdr.h" -o "$OBJ/pch_hdr.clang.pch" >"$LOGS/pch2.clang.gen.log" 2>&1
echo "probe,pch_gen,clang,-,full,rc=$?,0,0,0,$LOGS/pch2.clang.gen.log" >>"$FACTS"
$CLANG -std=gnu99 -fc99-inline-fallback -Wc99-inline-fallback -include-pch "$OBJ/pch_hdr.clang.pch" -I"$OBJ" -O0 -c "$OBJ/pch_use.c" -o "$OBJ/pch_use.clang.O0.o" >"$LOGS/pch2.clang.use.log" 2>&1
echo "probe,pch_use,clang,-O0,full,rc=$?,0,0,0,$LOGS/pch2.clang.use.log" >>"$FACTS"
[ -f "$OBJ/pch_use.clang.O0.o" ] && readelf -sW "$OBJ/pch_use.clang.O0.o" >"$LOGS/pch2.clang.use.syms" 2>&1
# C.2 gcc：带 flag 生成 PCH，再用 PCH 编译 TU
$GCC -std=gnu99 -fc99-inline-fallback -x c-header "$OBJ/pch_hdr.h" -o "$OBJ/pch_hdr.gcc.h.gch" >"$LOGS/pch2.gcc.gen.log" 2>&1
echo "probe,pch_gen,gcc,-,full,rc=$?,0,0,0,$LOGS/pch2.gcc.gen.log" >>"$FACTS"
$GCC -std=gnu99 -fc99-inline-fallback -Wc99-inline-fallback -I"$OBJ" -O0 -c "$OBJ/pch_use.c" -o "$OBJ/pch_use.gcc.O0.o" >"$LOGS/pch2.gcc.use.log" 2>&1
echo "probe,pch_use,gcc,-O0,full,rc=$?,0,0,0,$LOGS/pch2.gcc.use.log" >>"$FACTS"
[ -f "$OBJ/pch_use.gcc.O0.o" ] && readelf -sW "$OBJ/pch_use.gcc.O0.o" >"$LOGS/pch2.gcc.use.syms" 2>&1
# C.3 gcc PCH 与 flag 不一致诊断探针（GCC 原生 PCH 校验）：不带 flag 生成、带 flag 使用
$GCC -std=gnu99 -x c-header "$OBJ/pch_hdr.h" -o "$OBJ/pch_hdr.gcc.h.gch" >/dev/null 2>&1
$GCC -std=gnu99 -fc99-inline-fallback -I"$OBJ" -O0 -c "$OBJ/pch_use.c" -o /dev/null >"$LOGS/pch2.gcc.mismatch.log" 2>&1
echo "probe,pch_mismatch,gcc,-O0,full,rc=$?,0,0,0,$LOGS/pch2.gcc.mismatch.log" >>"$FACTS"

echo "FIX2 DONE"
