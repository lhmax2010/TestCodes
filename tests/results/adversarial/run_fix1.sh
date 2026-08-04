#!/usr/bin/env bash
# 补测轮 1：修正 LTO harness 缺陷（clang→lld；gcc→-flto/-ffat-lto-objects），
# -O0 归档/混链去重取证，freestanding 带调用者，noinline 碰撞探针等。
set -uo pipefail
WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
ADV=$WS/tests/results/adversarial
CASES=$ADV/cases; LOGS=$ADV/logs; OBJ=$ADV/obj; EXE=$ADV/run/exe
CLANG=$WS/build/llvm-r6/bin/clang; GCC=$WS/build/gcc-r6/install/bin/gcc
AR=/usr/bin/ar
mkdir -p "$LOGS" "$OBJ" "$EXE"
FACTS=$ADV/facts.csv

link_run2() { # label cc lld(0/1) objs...
  local label=$1 cc=$2 uselld=$3; shift 3
  local ccbin; [ "$cc" = clang ] && ccbin=$CLANG || ccbin=$GCC
  local exe=$EXE/$label; rm -f "$exe"
  local lf=(); [ "$uselld" = 1 ] && lf=(-fuse-ld=lld "-B$WS/build/llvm-r6/bin")
  "$ccbin" "${lf[@]}" "$@" -o "$exe" >"$LOGS/$label.link.log" 2>&1
  local lrc=$?; local rrc=- rout=-
  if [ $lrc -eq 0 ]; then "$exe" >"$LOGS/$label.run.log" 2>&1; rrc=$?; rout=$(head -c 200 "$LOGS/$label.run.log" | tr '\n' '|'); fi
  echo "linkrun,$label,$cc,lld=$uselld,link_rc=$lrc,run_rc=$rrc,out=$rout,0,0,$LOGS/$label.link.log" >>"$FACTS"
}

#### A) LTO 修正重跑 ####
# Clang: slim full / thin，lld 链接
for lto in full thin; do
  for variant in same divergent; do
    tu2=i1_tu2; [ "$variant" = divergent ] && tu2=i1_tu2_divergent
    for mode in base full; do
      o1=$OBJ/lto2_clang_${lto}_${variant}_${mode}_tu1.o; o2=$OBJ/lto2_clang_${lto}_${variant}_${mode}_tu2.o; om=$OBJ/lto2_clang_${lto}_${variant}_${mode}_main.o
      fl=(); [ "$mode" = full ] && fl=(-fc99-inline-fallback)
      $CLANG -std=gnu99 -O2 -flto=$lto "${fl[@]}" -c "$CASES/i1_tu1.c" -o "$o1" >"$LOGS/lto2.clang.$lto.$variant.$mode.tu1.log" 2>&1
      echo "compile,lto2_tu1_$variant,clang,-O2-$lto,$mode,rc=$?,0,0,0,$LOGS/lto2.clang.$lto.$variant.$mode.tu1.log" >>"$FACTS"
      $CLANG -std=gnu99 -O2 -flto=$lto "${fl[@]}" -c "$CASES/$tu2.c" -o "$o2" >"$LOGS/lto2.clang.$lto.$variant.$mode.tu2.log" 2>&1
      $CLANG -std=gnu99 -O2 -flto=$lto -c "$CASES/i_main.c" -o "$om" >/dev/null 2>&1
      link_run2 "lr_lto2.clang.$lto.$variant.$mode" clang 1 "$o1" "$o2" "$om"
      [ -f "$EXE/lr_lto2.clang.$lto.$variant.$mode" ] && readelf -sW "$EXE/lr_lto2.clang.$lto.$variant.$mode" | grep -c 'c99if' >"$LOGS/lr_lto2.clang.$lto.$variant.$mode.c99count" 2>&1
    done
  done
done
# GCC: slim (-flto) 与 fat (-flto -ffat-lto-objects)
for kind in slim fat; do
  ff=(-flto); [ "$kind" = fat ] && ff=(-flto -ffat-lto-objects)
  for variant in same divergent; do
    tu2=i1_tu2; [ "$variant" = divergent ] && tu2=i1_tu2_divergent
    for mode in base full; do
      o1=$OBJ/lto2_gcc_${kind}_${variant}_${mode}_tu1.o; o2=$OBJ/lto2_gcc_${kind}_${variant}_${mode}_tu2.o; om=$OBJ/lto2_gcc_${kind}_${variant}_${mode}_main.o
      fl=(); [ "$mode" = full ] && fl=(-fc99-inline-fallback)
      $GCC -std=gnu99 -O2 "${ff[@]}" "${fl[@]}" -c "$CASES/i1_tu1.c" -o "$o1" >"$LOGS/lto2.gcc.$kind.$variant.$mode.tu1.log" 2>&1
      echo "compile,lto2_tu1_$variant,gcc,-O2-$kind,$mode,rc=$?,0,0,0,$LOGS/lto2.gcc.$kind.$variant.$mode.tu1.log" >>"$FACTS"
      $GCC -std=gnu99 -O2 "${ff[@]}" "${fl[@]}" -c "$CASES/$tu2.c" -o "$o2" >"$LOGS/lto2.gcc.$kind.$variant.$mode.tu2.log" 2>&1
      $GCC -std=gnu99 -O2 "${ff[@]}" -c "$CASES/i_main.c" -o "$om" >/dev/null 2>&1
      link_run2 "lr_lto2.gcc.$kind.$variant.$mode" gcc 0 "$o1" "$o2" "$om"
      [ -f "$EXE/lr_lto2.gcc.$kind.$variant.$mode" ] && readelf -sW "$EXE/lr_lto2.gcc.$kind.$variant.$mode" | grep -c 'c99if' >"$LOGS/lr_lto2.gcc.$kind.$variant.$mode.c99count" 2>&1
    done
  done
done

#### B) i4 归档 / i5 混链：-O0 重跑（fallback 存活，检验 comdat 去重） ####
for cc in clang gcc; do
  ccbin=$CLANG; [ "$cc" = gcc ] && ccbin=$GCC
  $ccbin -std=gnu99 -O0 -fc99-inline-fallback -c "$CASES/i4_lib_member.c" -o "$OBJ/i4O0_lib.$cc.o" >"$LOGS/i4O0.lib.$cc.log" 2>&1
  $ccbin -std=gnu99 -O0 -fc99-inline-fallback -c "$CASES/i4_main.c" -o "$OBJ/i4O0_main.$cc.o" >"$LOGS/i4O0.main.$cc.log" 2>&1
  rm -f "$OBJ/i4O0.$cc.a"; $AR rcs "$OBJ/i4O0.$cc.a" "$OBJ/i4O0_lib.$cc.o"
  link_run2 "lr_i4O0.$cc.bfd" "$cc" 0 "$OBJ/i4O0_main.$cc.o" "$OBJ/i4O0.$cc.a"
  link_run2 "lr_i4O0.$cc.lld" "$cc" 1 "$OBJ/i4O0_main.$cc.o" "$OBJ/i4O0.$cc.a"
  for l in bfd lld; do
    e=$EXE/lr_i4O0.$cc.$l
    [ -f "$e" ] && { echo "=== $e c99if syms:"; readelf -sW "$e" | grep 'c99if'; } >>"$LOGS/i4O0.$cc.dedup.log" 2>&1
  done
done
# 跨编译器归档（-O0）
rm -f "$OBJ/i4O0.xa"; $AR rcs "$OBJ/i4O0.xa" "$OBJ/i4O0_lib.clang.o"
link_run2 "lr_i4O0cross.gccmain_clanglib" gcc 0 "$OBJ/i4O0_main.gcc.o" "$OBJ/i4O0.xa"
link_run2 "lr_i4O0cross.clangmain_gcclib" clang 0 "$OBJ/i4O0_main.clang.o" <($AR rcs "$OBJ/i4O0.xg.a" "$OBJ/i4O0_lib.gcc.o" >/dev/null 2>&1; echo "$OBJ/i4O0.xg.a")
# i5 混链 -O0：组 key 比对 + 链接运行
$CLANG -std=gnu99 -O0 -fc99-inline-fallback -c "$CASES/i1_tu1.c" -o "$OBJ/i5O0_tu1.clang.o" >/dev/null 2>&1
$GCC   -std=gnu99 -O0 -fc99-inline-fallback -c "$CASES/i1_tu2.c" -o "$OBJ/i5O0_tu2.gcc.o" >/dev/null 2>&1
readelf -gW "$OBJ/i5O0_tu1.clang.o" >"$LOGS/i5O0.tu1.clang.groups" 2>&1
readelf -gW "$OBJ/i5O0_tu2.gcc.o"  >"$LOGS/i5O0.tu2.gcc.groups" 2>&1
readelf -x .group "$OBJ/i5O0_tu1.clang.o" >"$LOGS/i5O0.tu1.clang.grouphex" 2>&1 || true
readelf -x .group "$OBJ/i5O0_tu2.gcc.o"  >"$LOGS/i5O0.tu2.gcc.grouphex" 2>&1 || true
$CLANG -std=gnu99 -O0 -c "$CASES/i_main.c" -o "$OBJ/i5O0_main.o" >/dev/null 2>&1
link_run2 "lr_i5O0.bfd" clang 0 "$OBJ/i5O0_tu1.clang.o" "$OBJ/i5O0_tu2.gcc.o" "$OBJ/i5O0_main.o"
link_run2 "lr_i5O0.lld" clang 1 "$OBJ/i5O0_tu1.clang.o" "$OBJ/i5O0_tu2.gcc.o" "$OBJ/i5O0_main.o"
[ -f "$EXE/lr_i5O0.bfd" ] && readelf -sW "$EXE/lr_i5O0.bfd" | grep 'c99if' >"$LOGS/i5O0.bfd.dedup.log" 2>&1

#### C) freestanding main 带调用者（§3.8④ 探针） ####
cat > "$OBJ/j38c.c" <<'EOF'
inline int main(void) { return 0; }
int call_it(void) { return main(); }
EOF
for cc in clang gcc; do
  ccbin=$CLANG; [ "$cc" = gcc ] && ccbin=$GCC
  $ccbin -std=gnu99 -O2 -ffreestanding -fc99-inline-fallback -Wc99-inline-fallback -c "$OBJ/j38c.c" -o "$OBJ/j38c.$cc.o" >"$LOGS/j38c.$cc.log" 2>&1
  echo "compile,j38c_freestanding_caller,$cc,-O2,full,rc=$?,0,0,0,$LOGS/j38c.$cc.log" >>"$FACTS"
  [ -f "$OBJ/j38c.$cc.o" ] && readelf -sW "$OBJ/j38c.$cc.o" >"$LOGS/j38c.$cc.syms" 2>&1
done

#### D) f2 碰撞 noinline 变体（验证 GCC 碰撞检查是否随 fallback 存活而触发） ####
cat > "$OBJ/f2n.c" <<'EOF'
int collision(void) __asm__("f.c99if");
int collision(void) { return 2; }
inline int f(void) __attribute__((noinline));
inline int f(void) { return 1; }
int g(void) { return f() + collision(); }
EOF
for cc in clang gcc; do
  ccbin=$CLANG; [ "$cc" = gcc ] && ccbin=$GCC
  for opt in -O0 -O2; do
    rm -f "$OBJ/f2n.$cc.$opt.o"
    $ccbin -std=gnu99 $opt -fc99-inline-fallback -Wc99-inline-fallback -c "$OBJ/f2n.c" -o "$OBJ/f2n.$cc.$opt.o" >"$LOGS/f2n.$cc.$opt.log" 2>&1
    echo "compile,f2n_noinline_collision,$cc,$opt,full,rc=$?,oexists=$([ -f $OBJ/f2n.$cc.$opt.o ] && echo y || echo n),0,0,$LOGS/f2n.$cc.$opt.log" >>"$FACTS"
    [ -f "$OBJ/f2n.$cc.$opt.o" ] && readelf -sW "$OBJ/f2n.$cc.$opt.o" >"$LOGS/f2n.$cc.$opt.syms" 2>&1
  done
done

#### E) j6 alias 字符串：base vs full 失败形态对照 ####
for cc in clang gcc; do
  ccbin=$CLANG; [ "$cc" = gcc ] && ccbin=$GCC
  for mode in base full; do
    rm -f "$OBJ/j6.$cc.$mode.o"
    $ccbin -std=gnu99 -O2 $( [ "$mode" = full ] && echo '-fc99-inline-fallback -Wc99-inline-fallback' ) -c "$CASES/j6_alias_string.c" -o "$OBJ/j6.$cc.$mode.o" >"$LOGS/j6.$cc.$mode.log" 2>&1
    echo "compile,j6_alias_string,$cc,-O2,$mode,rc=$?,oexists=$([ -f $OBJ/j6.$cc.$mode.o ] && echo y || echo n),0,0,$LOGS/j6.$cc.$mode.log" >>"$FACTS"
  done
done

#### F) c3 musttail IR 级取证（改名后 musttail 标记保留） ####
$CLANG -std=gnu99 -O0 -fc99-inline-fallback -S -emit-llvm "$CASES/c3_musttail.c" -o "$LOGS/c3_musttail.ll" 2>/dev/null
grep -E 'musttail|c99if' "$LOGS/c3_musttail.ll" | head -10 >>"$LOGS/c3_musttail.ll.evidence"

#### G) c1 gcc -Os parity 隔离：base vs wonly .text（证明 -W 零副作用、-f 引起差异） ####
$GCC -std=gnu99 -Os -Wc99-inline-fallback -c "$CASES/c1_recursion.c" -o "$OBJ/c1.gcc.Os.wonly.o" >/dev/null 2>&1
{ echo "--- base .text:"; objdump -s -j .text "$OBJ/c1_recursion.gcc.-Os.base.o" | sed '1,4d'
  echo "--- wonly .text:"; objdump -s -j .text "$OBJ/c1.gcc.Os.wonly.o" | sed '1,4d'
  echo "--- full .text:"; objdump -s -j .text "$OBJ/c1_recursion.gcc.-Os.full.o" | sed '1,4d'
} >"$LOGS/c1.gcc.Os.parity.log"
# 追加 parity 范围：c2 mutual gcc -Os、j45 gcc -Os
for c in c2_mutual j45_variadic; do
  $GCC -std=gnu99 -Os -c "$CASES/$c.c" -o "$OBJ/$c.gcc.Os.base.o" >/dev/null 2>&1
  ta=$(objdump -s -j .text "$OBJ/$c.gcc.Os.base.o" 2>/dev/null | sed '1,4d')
  tb=$(objdump -s -j .text "$OBJ/$c.gcc.-Os.full.o" 2>/dev/null | sed '1,4d')
  [ "$ta" = "$tb" ] && r=TEXT-IDENTICAL || r=TEXT-DIFF
  echo "textid,$c,gcc,-Os,base-vs-full,$r,0,0,0," >>"$FACTS"
done
# Clang c1 -Os base 对照已有 textid=IDENTICAL；补 clang c2/j45
for c in c2_mutual j45_variadic; do
  $CLANG -std=gnu99 -Os -c "$CASES/$c.c" -o "$OBJ/$c.clang.Os.base.o" >/dev/null 2>&1
  ta=$(objdump -s -j .text "$OBJ/$c.clang.Os.base.o" 2>/dev/null | sed '1,4d')
  tb=$(objdump -s -j .text "$OBJ/$c.clang.-Os.full.o" 2>/dev/null | sed '1,4d')
  [ "$ta" = "$tb" ] && r=TEXT-IDENTICAL || r=TEXT-DIFF
  echo "textid,$c,clang,-Os,base-vs-full,$r,0,0,0," >>"$FACTS"
done

echo "FIX1 DONE"
