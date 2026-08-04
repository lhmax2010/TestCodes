#!/usr/bin/env bash
# 对抗性测试总 runner（Phase 1 C99 inline fallback）。
# 全部命令真实执行；原始输出落 logs/，对象/可执行落 obj/ 与 run/exe。
# 本脚本只采集事实（facts.csv），判定在分析阶段完成。
set -uo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
ADV=$WS/tests/results/adversarial
CASES=$ADV/cases
LOGS=$ADV/logs
OBJ=$ADV/obj
RUN=$ADV/run
EXE=$RUN/exe
CLANG=$WS/build/llvm-r6/bin/clang
GCC=$WS/build/gcc-r6/install/bin/gcc
LLD=$WS/build/llvm-r6/bin/ld.lld
AR=/usr/bin/ar
READELF=/usr/bin/readelf
OBJDUMP=/usr/bin/objdump

mkdir -p "$LOGS" "$OBJ" "$EXE"
FACTS=$ADV/facts.csv
: >"$FACTS"
echo "cell,case,compiler,opt,mode,rc,ndiag,nc99if_defined,nund_target,detail" >>"$FACTS"

cc_of() { [ "$1" = clang ] && printf '%s' "$CLANG" || printf '%s' "$GCC"; }

flags_of() {
  case "$1" in
    full)  printf '%s' '-fc99-inline-fallback -Wc99-inline-fallback' ;;
    wonly) printf '%s' '-Wc99-inline-fallback' ;;
    fonly) printf '%s' '-fc99-inline-fallback' ;;
    base)  printf '%s' '' ;;
  esac
}

# compile_cell <case> <cc> <opt> <mode> <std> [extra...]
compile_cell() {
  local case=$1 cc=$2 opt=$3 mode=$4 std=$5; shift 5
  local src=$CASES/$case.c
  local ccbin; ccbin=$(cc_of "$cc")
  local stem=$LOGS/${case}.${cc}.${opt}.${mode}
  local out=$OBJ/${case}.${cc}.${opt}.${mode}.o
  rm -f "$out"
  # shellcheck disable=SC2046
  "$ccbin" -std=$std $opt $(flags_of "$mode") "$@" -c "$src" -o "$out" >"$stem.log" 2>&1
  local rc=$?
  local ndiag=0 nc99=0 nund=0
  ndiag=$(grep -c 'warning:' "$stem.log")
  if [ -f "$out" ]; then
    $READELF -sW "$out" >"$stem.syms" 2>&1
    $READELF -SW "$out" >"$stem.secs" 2>&1
    $READELF -gW "$out" >"$stem.groups" 2>&1
    $OBJDUMP -dr "$out" >"$stem.disasm" 2>&1
    nc99=$(awk '$7 != "UND" && $8 ~ /\.c99if$/ {n++} END {print n+0}' "$stem.syms")
    nund=$(awk '$7 == "UND" && ($8 == "f" || $8 == "h") {n++} END {print n+0}' "$stem.syms")
  fi
  echo "compile,$case,$cc,$opt,$mode,$rc,$ndiag,$nc99,$nund,$stem.log" >>"$FACTS"
  return $rc
}

# byteid <case> <cc> <opt> <modeA> <modeB> <std> [extra...]  —— 产物逐字节比较
byteid() {
  local case=$1 cc=$2 opt=$3 ma=$4 mb=$5 std=$6; shift 6
  compile_cell "$case" "$cc" "$opt" "$ma" "$std" "$@"
  compile_cell "$case" "$cc" "$opt" "$mb" "$std" "$@"
  local oa=$OBJ/${case}.${cc}.${opt}.${ma}.o ob=$OBJ/${case}.${cc}.${opt}.${mb}.o
  local res=NA
  if [ -f "$oa" ] && [ -f "$ob" ]; then
    if cmp -s "$oa" "$ob"; then res=IDENTICAL; else res=DIFF; fi
  fi
  echo "byteid,$case,$cc,$opt,$ma-vs-$mb,$res,0,0,0," >>"$FACTS"
}

# textid <case> <cc> <opt> —— base 与 full 的 .text 字节比较（g 代码零扰动）
textid() {
  local case=$1 cc=$2 opt=$3
  local oa=$OBJ/${case}.${cc}.${opt}.base.o ob=$OBJ/${case}.${cc}.${opt}.full.o
  local res=NA
  if [ -f "$oa" ] && [ -f "$ob" ]; then
    local ta tb
    ta=$($OBJDUMP -s -j .text "$oa" 2>/dev/null | sed '1,4d')
    tb=$($OBJDUMP -s -j .text "$ob" 2>/dev/null | sed '1,4d')
    if [ "$ta" = "$tb" ]; then res=TEXT-IDENTICAL; else res=TEXT-DIFF; fi
  fi
  echo "textid,$case,$cc,$opt,base-vs-full,$res,0,0,0," >>"$FACTS"
}

# link_run <label> <cc> <maincase.o...> —— 链接（默认驱动链接器）并运行
# 参数: label cc use_lld(0/1) obj... ；全局记录链接 rc 与运行输出
link_run() {
  local label=$1 cc=$2 uselld=$3; shift 3
  local ccbin; ccbin=$(cc_of "$cc")
  local exe=$EXE/$label
  local lflags=()
  [ "$uselld" = 1 ] && lflags=(-fuse-ld=lld "-B$WS/build/llvm-r6/bin")
  rm -f "$exe"
  "$ccbin" "${lflags[@]}" "$@" -o "$exe" >"$LOGS/$label.link.log" 2>&1
  local lrc=$?
  local rrc=- rout=-
  if [ $lrc -eq 0 ]; then
    "$exe" >"$LOGS/$label.run.log" 2>&1
    rrc=$?
    rout=$(head -c 200 "$LOGS/$label.run.log" | tr '\n' '|')
  fi
  echo "linkrun,$label,$cc,lld=$uselld,link_rc=$lrc,run_rc=$rrc,out=$rout,0,0,$LOGS/$label.link.log" >>"$FACTS"
}

############################################################
# 1) 单 TU 编译矩阵（full 模式 × 双编译器 × -O0/-O2/-Os）
############################################################
SINGLE="a1_void_discard a2_comma_discard a3_stmt_expr a4_if0_assign \
 b1_self_arg b2_multi_arg b3_ptr_return \
 c1_recursion c2_mutual c4_builtin_expect \
 d1_ctor_addr d1b_ctor_only d2_section_used d3_pragma_vis_hidden d3b_pragma_vis_default \
 d4_pragma_weak d4b_attr_weak d5_redecl_weak d6_ifunc \
 e1_macro_header e2_macro_name \
 f1_asm_label f2_asm_collision f2b_asm_collision_renamed \
 j1_sizeof_addr j1b_sizeof_call j2_typeof j6_alias_string j9a_noinline j9b_always_inline \
 j13_granularity j14_dead_static_addr j16_global_init j28_mixed j29_unreferenced j30_dead_caller \
 j34_block_extern j35_prior_plain_decl j42_later_extern j45_variadic j47_collision_excluded \
 j49_fullhouse i0_parity"

for c in $SINGLE; do
  for cc in clang gcc; do
    for opt in -O0 -O2 -Os; do
      compile_cell "$c" "$cc" "$opt" full gnu99
    done
  done
done

# c3 musttail：Clang 全轴；GCC 单侧记录（14.2 无该属性=基线解析错误）
for opt in -O0 -O2 -Os; do compile_cell c3_musttail clang "$opt" full gnu99; done
compile_cell c3_musttail gcc -O2 full gnu99
compile_cell c3_musttail gcc -O2 base gnu99

############################################################
# 2) 纯 -W 字节一致性（契约：wonly 产物与 base 逐字节一致）
############################################################
BYTEID_SET="a1_void_discard c1_recursion c2_mutual j9a_noinline j45_variadic e1_macro_header f1_asm_label d3_pragma_vis_hidden b1_self_arg d2_section_used j16_global_init i0_parity"
for c in $BYTEID_SET; do
  for cc in clang gcc; do
    for opt in -O0 -O2; do
      byteid "$c" "$cc" "$opt" base wonly gnu99
    done
  done
done
# fonly 静默性（-f 不带 -W 应零诊断但仍改写）
compile_cell a1_void_discard clang -O2 fonly gnu99
compile_cell a1_void_discard gcc -O2 fonly gnu99
# parity：base vs full 的 .text 字节一致（-O2/-Os，全内联断言配套）
for cc in clang gcc; do
  for opt in -O2 -Os; do
    compile_cell i0_parity "$cc" "$opt" base gnu99
    textid i0_parity "$cc" "$opt"
    compile_cell c1_recursion "$cc" "$opt" base gnu99
    textid c1_recursion "$cc" "$opt"
  done
done

############################################################
# 3) gnu89 no-op（R2；base vs full 亦应逐字节一致）
############################################################
for cc in clang gcc; do
  for opt in -O0 -O2; do
    byteid g1_gnu89 "$cc" "$opt" base full gnu89
  done
  # -fgnu89-inline 变体（C99 模式下翻转 inline 语义）
  byteid g1_gnu89 "$cc" -O2 base full gnu99 -fgnu89-inline
done

############################################################
# 4) C++ 静默 no-op（含 -Werror；base vs full 逐字节一致）
############################################################
for cc in clang gcc; do
  ccbin=$(cc_of "$cc")
  for opt in -O0 -O2; do
    for mode in base full; do
      stem=$LOGS/h1_cpp.$cc.$opt.$mode
      out=$OBJ/h1_cpp.$cc.$opt.$mode.o
      rm -f "$out"
      "$ccbin" $opt $(flags_of "$mode") -Werror -c "$CASES/h1_cpp.cc" -o "$out" >"$stem.log" 2>&1
      rc=$?
      ndiag=$(grep -c 'warning:' "$stem.log")
      nbytes=0; [ -f "$out" ] && nbytes=$(stat -c%s "$out")
      echo "compile,h1_cpp,$cc,$opt,$mode,$rc,$ndiag,0,0,$stem.log bytes=$nbytes" >>"$FACTS"
    done
    res=NA
    [ -f "$OBJ/h1_cpp.$cc.$opt.base.o" ] && [ -f "$OBJ/h1_cpp.$cc.$opt.full.o" ] && {
      cmp -s "$OBJ/h1_cpp.$cc.$opt.base.o" "$OBJ/h1_cpp.$cc.$opt.full.o" && res=IDENTICAL || res=DIFF
    }
    echo "byteid,h1_cpp,$cc,$opt,base-vs-full,$res,0,0,0,-Werror" >>"$FACTS"
  done
done

############################################################
# 5) 链接/运行矩阵：base 与 full 双模式对照
#    无 provider 链接（自包含断言）+ 有 provider 链接运行（行为一致断言）
############################################################
# case -> main:provider
declare -A RUNMAP=(
  [a1_void_discard]=main_g10:p_f_int
  [a2_comma_discard]=main_g10:p_f_int
  [a3_stmt_expr]=main_g10:p_f_int
  [a4_if0_assign]=main_g10:p_f_int
  [b1_self_arg]=main_gvoid:p_f_voidptr
  [b2_multi_arg]=main_gvoid:p_f_3arg
  [b3_ptr_return]=main_gvoid:p_f_int
  [c1_recursion]=main_g10:p_f_int
  [c2_mutual]=main_g10:p_fh_mutual
  [c4_builtin_expect]=main_g10:p_f_int
  [d1_ctor_addr]=main_gcall_void:p_f_void
  [d1b_ctor_only]=main_gcall_void:p_f_void
  [d2_section_used]=main_g10:p_f_int
  [d3_pragma_vis_hidden]=main_g10:p_f_int
  [d3b_pragma_vis_default]=main_g10:p_f_int
  [d4_pragma_weak]=main_g10:p_f_int
  [d4b_attr_weak]=main_g10:p_f_int
  [d5_redecl_weak]=main_g10:p_f_int
  [f1_asm_label]=main_g10:p_h_int
  [j1_sizeof_addr]=main_g10:p_f_int
  [j1b_sizeof_call]=main_g10:p_f_int
  [j2_typeof]=main_g10:p_f_int
  [j9a_noinline]=main_g10:p_f_int
  [j9b_always_inline]=main_g10:p_f_int
  [j13_granularity]=main_j13:p_fh_int
  [j14_dead_static_addr]=main_g10:p_f_int
  [j16_global_init]=main_j16:p_f_int
  [j29_unreferenced]=main_g10:p_none
  [j30_dead_caller]=main_g10:p_none
  [j34_block_extern]=main_g10:p_f_int
  [j45_variadic]=main_g10:p_f_variadic
  [j49_fullhouse]=main_g10:p_f_int
)

for c in "${!RUNMAP[@]}"; do
  IFS=: read -r mainf provf <<<"${RUNMAP[$c]}"
  for cc in clang gcc; do
    ccbin=$(cc_of "$cc")
    # main 与 provider 只用基线语义编译一次
    "$ccbin" -std=gnu99 -O2 -c "$RUN/$mainf.c" -o "$OBJ/run_$mainf.$cc.o" >/dev/null 2>&1
    "$ccbin" -std=gnu99 -O2 -c "$RUN/$provf.c" -o "$OBJ/run_$provf.$cc.o" >/dev/null 2>&1
    for mode in base full; do
      compile_cell "$c" "$cc" -O2 "$mode" gnu99 >/dev/null 2>&1
      co=$OBJ/${c}.${cc}.-O2.${mode}.o
      [ -f "$co" ] || continue
      link_run "lr_${c}.${cc}.${mode}.noprov" "$cc" 0 "$co" "$OBJ/run_$mainf.$cc.o"
      link_run "lr_${c}.${cc}.${mode}.prov"   "$cc" 0 "$co" "$OBJ/run_$mainf.$cc.o" "$OBJ/run_$provf.$cc.o"
    done
  done
done

############################################################
# 6) j27 跨 TU：退出 TU(UND f) + 改写 TU(f.c99if) 混链
############################################################
for cc in clang gcc; do
  for mode in base full; do
    compile_cell j27_tu1_exit "$cc" -O2 "$mode" gnu99 >/dev/null 2>&1
    compile_cell j27_tu2_rewritten "$cc" -O2 "$mode" gnu99 >/dev/null 2>&1
  done
  ccbin=$(cc_of "$cc")
  "$ccbin" -std=gnu99 -O2 -c "$CASES/j27_provider.c" -o "$OBJ/j27_provider.$cc.o" >/dev/null 2>&1
  "$ccbin" -std=gnu99 -O2 -c "$CASES/j27_main.c" -o "$OBJ/j27_main.$cc.o" >/dev/null 2>&1
  for mode in base full; do
    t1=$OBJ/j27_tu1_exit.$cc.-O2.$mode.o t2=$OBJ/j27_tu2_rewritten.$cc.-O2.$mode.o
    [ -f "$t1" ] && [ -f "$t2" ] || continue
    link_run "lr_j27.$cc.$mode.noprov" "$cc" 0 "$t1" "$t2" "$OBJ/j27_main.$cc.o"
    link_run "lr_j27.$cc.$mode.prov"   "$cc" 0 "$t1" "$t2" "$OBJ/j27_main.$cc.o" "$OBJ/j27_provider.$cc.o"
    link_run "lr_j27.$cc.$mode.prov_lld" "$cc" 1 "$t1" "$t2" "$OBJ/j27_main.$cc.o" "$OBJ/j27_provider.$cc.o"
  done
done

############################################################
# 7) LTO：同编译器两 TU .c99if comdat 合并（fat/thin），含 divergent body 与基线对照
############################################################
for cc in clang gcc; do
  ccbin=$(cc_of "$cc")
  ltos="full"; [ "$cc" = clang ] && ltos="full thin"
  for lto in $ltos; do
    for variant in same divergent; do
      tu2=i1_tu2; [ "$variant" = divergent ] && tu2=i1_tu2_divergent
      for mode in base full; do
        o1=$OBJ/lto_${cc}_${lto}_${variant}_${mode}_tu1.o
        o2=$OBJ/lto_${cc}_${lto}_${variant}_${mode}_tu2.o
        om=$OBJ/lto_${cc}_${lto}_${variant}_${mode}_main.o
        fl=(); [ "$mode" = full ] && fl=(-fc99-inline-fallback)
        "$ccbin" -std=gnu99 -O2 -flto=$lto "${fl[@]}" -c "$CASES/i1_tu1.c" -o "$o1" >"$LOGS/lto.$cc.$lto.$variant.$mode.tu1.log" 2>&1
        "$ccbin" -std=gnu99 -O2 -flto=$lto "${fl[@]}" -c "$CASES/$tu2.c" -o "$o2" >"$LOGS/lto.$cc.$lto.$variant.$mode.tu2.log" 2>&1
        "$ccbin" -std=gnu99 -O2 -flto=$lto -c "$CASES/i_main.c" -o "$om" >"$LOGS/lto.$cc.$lto.$variant.$mode.main.log" 2>&1
        link_run "lr_lto.$cc.$lto.$variant.$mode" "$cc" 0 "$o1" "$o2" "$om"
        exe=$EXE/lr_lto.$cc.$lto.$variant.$mode
        [ -f "$exe" ] && $READELF -sW "$exe" >"$LOGS/lr_lto.$cc.$lto.$variant.$mode.syms" 2>&1
      done
    done
  done
done
# GCC -flto=thin 支持度记录
$GCC -std=gnu99 -O2 -flto=thin -c "$CASES/i1_tu1.c" -o /dev/null >"$LOGS/lto.gcc.thin.probe.log" 2>&1
echo "probe,gcc_thin_lto,gcc,-O2,probe,rc=$?,0,0,0,$LOGS/lto.gcc.thin.probe.log" >>"$FACTS"

############################################################
# 8) 归档跨界 comdat 去重（i4；系统 ar，bfd/lld 双链接器负向断言）
############################################################
for cc in clang gcc; do
  ccbin=$(cc_of "$cc")
  "$ccbin" -std=gnu99 -O2 -fc99-inline-fallback -c "$CASES/i4_lib_member.c" -o "$OBJ/i4_lib_member.$cc.o" >"$LOGS/i4.lib.$cc.log" 2>&1
  "$ccbin" -std=gnu99 -O2 -fc99-inline-fallback -c "$CASES/i4_main.c" -o "$OBJ/i4_main.$cc.o" >"$LOGS/i4.main.$cc.log" 2>&1
  rm -f "$OBJ/i4.$cc.a"
  $AR rcs "$OBJ/i4.$cc.a" "$OBJ/i4_lib_member.$cc.o"
  link_run "lr_i4.$cc.bfd" "$cc" 0 "$OBJ/i4_main.$cc.o" "$OBJ/i4.$cc.a"
  link_run "lr_i4.$cc.lld" "$cc" 1 "$OBJ/i4_main.$cc.o" "$OBJ/i4.$cc.a"
  # 基线对照：无 flag，主 TU UND f、归档成员亦 UND f → 链接应失败
  "$ccbin" -std=gnu99 -O2 -c "$CASES/i4_lib_member.c" -o "$OBJ/i4_lib_member.base.$cc.o" >/dev/null 2>&1
  "$ccbin" -std=gnu99 -O2 -c "$CASES/i4_main.c" -o "$OBJ/i4_main.base.$cc.o" >/dev/null 2>&1
  rm -f "$OBJ/i4.base.$cc.a"; $AR rcs "$OBJ/i4.base.$cc.a" "$OBJ/i4_lib_member.base.$cc.o"
  link_run "lr_i4.$cc.base_bfd" "$cc" 0 "$OBJ/i4_main.base.$cc.o" "$OBJ/i4.base.$cc.a"
done
# 跨编译器归档：clang 归档成员 + gcc 主 TU（comdat key 逐字节一致断言的运行期验证）
$CLANG -std=gnu99 -O2 -fc99-inline-fallback -c "$CASES/i4_lib_member.c" -o "$OBJ/i4_lib_member.xclang.o" >/dev/null 2>&1
$GCC   -std=gnu99 -O2 -fc99-inline-fallback -c "$CASES/i4_main.c" -o "$OBJ/i4_main.xgcc.o" >/dev/null 2>&1
rm -f "$OBJ/i4.xclang.a"; $AR rcs "$OBJ/i4.xclang.a" "$OBJ/i4_lib_member.xclang.o"
link_run "lr_i4cross.gccmain_clanglib" gcc 0 "$OBJ/i4_main.xgcc.o" "$OBJ/i4.xclang.a"

############################################################
# 9) 跨编译器混链（非 LTO）：clang TU1 + gcc TU2 + main，comdat key 比对
############################################################
$CLANG -std=gnu99 -O2 -fc99-inline-fallback -c "$CASES/i1_tu1.c" -o "$OBJ/i5_tu1.clang.o" >"$LOGS/i5.tu1.clang.log" 2>&1
$GCC   -std=gnu99 -O2 -fc99-inline-fallback -c "$CASES/i1_tu2.c" -o "$OBJ/i5_tu2.gcc.o" >"$LOGS/i5.tu2.gcc.log" 2>&1
$READELF -gW "$OBJ/i5_tu1.clang.o" >"$LOGS/i5.tu1.clang.groups" 2>&1
$READELF -gW "$OBJ/i5_tu2.gcc.o"  >"$LOGS/i5.tu2.gcc.groups" 2>&1
$READELF -sW "$OBJ/i5_tu1.clang.o" >"$LOGS/i5.tu1.clang.syms" 2>&1
$READELF -sW "$OBJ/i5_tu2.gcc.o"  >"$LOGS/i5.tu2.gcc.syms" 2>&1
$CLANG -std=gnu99 -O2 -c "$CASES/i_main.c" -o "$OBJ/i5_main.o" >/dev/null 2>&1
link_run "lr_i5.clangdriver_bfd" clang 0 "$OBJ/i5_tu1.clang.o" "$OBJ/i5_tu2.gcc.o" "$OBJ/i5_main.o"
link_run "lr_i5.clangdriver_lld" clang 1 "$OBJ/i5_tu1.clang.o" "$OBJ/i5_tu2.gcc.o" "$OBJ/i5_main.o"
link_run "lr_i5.gccdriver_bfd"  gcc   0 "$OBJ/i5_tu1.clang.o" "$OBJ/i5_tu2.gcc.o" "$OBJ/i5_main.o"

############################################################
# 10) gnu89/freestanding/可见性 特殊单元
############################################################
for cc in clang gcc; do
  compile_cell j38_freestanding_main "$cc" -O2 full gnu99 -ffreestanding
  compile_cell j38_freestanding_main "$cc" -O2 base gnu99 -ffreestanding
  compile_cell j38b_hosted_main "$cc" -O2 full gnu99
  compile_cell j38b_hosted_main "$cc" -O2 base gnu99
  compile_cell j43_fvisibility "$cc" -O2 full gnu99 -fvisibility=hidden
  compile_cell j43_fvisibility "$cc" -O2 base gnu99 -fvisibility=hidden
done

############################################################
# 11) PCH 探针（spec：M1/M4 落地项，记录现状）
############################################################
cat > "$OBJ/pch_probe.h" <<'EOF'
inline int f(int x) { return x + 1; }
EOF
for cc in clang gcc; do
  ccbin=$(cc_of "$cc")
  "$ccbin" -std=gnu99 -fc99-inline-fallback -x c-header "$OBJ/pch_probe.h" -o "$OBJ/pch_probe.$cc.h.gch" >"$LOGS/pch.$cc.log" 2>&1
  echo "probe,pch,$cc,-,full,rc=$?,0,0,0,$LOGS/pch.$cc.log" >>"$FACTS"
done

echo "DONE. facts at $FACTS"
