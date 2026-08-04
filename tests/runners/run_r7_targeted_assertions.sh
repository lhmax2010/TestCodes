#!/usr/bin/env bash
# Ported from docs/llvm_optimize_docs/verification/r7/scripts/run_r7_targeted_assertions.sh
# 移植映射（详见 tests/README.md）：ARM→x86_64；qemu→原生；交叉工具→宿主工具；
# R_ARM_CALL/JUMP24→R_X86_64_PLT32；R_ARM_ABS32/GOT32/GOT_PREL→R_X86_64_(REX_GOTPCRELX|GOTPCREL|32|32S)。
# 断言格与判定逻辑逐格保留。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/r7-targeted"
CASES="$WS/tests/fixtures"
GCC="$WS/tests/wrappers/gcc.sh"
CLANG="$WS/tests/wrappers/clang.sh"
LLD="$WS/build/llvm-r6/bin/ld.lld"
OBJDUMP=objdump

mkdir -p "$OUT/results"
RESULTS="$OUT/results"
: >"$RESULTS/commands.txt"
printf '%s\n' \
  'id,compiler,opt,status,symbol_evidence,relocation_evidence,disasm_evidence,runtime_evidence,diagnostic_evidence,detail' \
  >"$OUT/assertions.csv"

gcc_r7() { "$GCC" "$@"; }
clang_r7() { "$CLANG" "$@"; }
dump_arm() { "$OBJDUMP" -dr "$1"; }   # 名称保留自原 runner（宿主 objdump）

record() { printf '%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' "$@" >>"$OUT/assertions.csv"; }

count_symbol() {
  local file=$1 name=$2
  awk -v name="$name" '$8 == name {n++} END {print n+0}' "$file"
}

# 符号名出现于重定位行尾（容忍 "+/- addend" 尾缀），且不匹配 f.c99if 前缀
reloc_refs_symbol() {  # $1=file $2=regex-class $3=symbol
  grep -qE "$2.* $3( [+-] .*)?\$" "$1"
}

compile_arm() {  # 名称保留自原 runner
  local compiler=$1; shift
  if [ "$compiler" = gcc ]; then gcc_r7 "$@"; else clang_r7 "$@"; fi
}

link_lld() { "$LLD" -e _start "$@"; }

run_qemu() {  # 原生执行（名称保留自原 runner）
  local exe=$1 log=$2
  set +e
  "$exe" >"$log" 2>&1
  local rc=$?
  set -e
  printf '%s' "$rc"
}

run_address_case() {
  local compiler=$1 case_name=$2 provider=$3 start=$4 opt=$5
  local other
  [ "$compiler" = gcc ] && other=clang || other=gcc
  local stem="$RESULTS/$compiler.$case_name.$opt"
  local source="$CASES/$case_name.c"
  local sym=pass reloc=pass disasm=pass runtime=pass diag=pass detail=ok

  printf '%s %s %s\n' "$compiler" "$case_name" "$opt" >>"$RESULTS/commands.txt"
  compile_arm "$compiler" -std=gnu11 "-$opt" -fno-inline \
    -fc99-inline-fallback -Wc99-inline-fallback -c "$source" \
    -o "$stem.candidate.o" >"$stem.compile.log" 2>&1
  compile_arm "$other" -std=gnu11 "-$opt" -fno-inline -c \
    "$CASES/$provider.c" -o "$stem.provider.o" \
    >"$stem.provider.log" 2>&1
  clang_r7 -c "$CASES/${start}_x86_64.S" -o "$stem.start.o" \
    >"$stem.start.log" 2>&1

  readelf -sW "$stem.candidate.o" >"$stem.symbols.txt"
  readelf -rW "$stem.candidate.o" >"$stem.relocations.txt"
  dump_arm "$stem.candidate.o" >"$stem.disassembly.txt"

  if [ "$(count_symbol "$stem.symbols.txt" f.c99if)" -ne 0 ] ||
     [ "$(awk '$7 == "UND" && $8 == "f" {n++} END {print n+0}' \
       "$stem.symbols.txt")" -lt 1 ]; then
    sym=fail
  fi
  if grep -qE 'f\.c99if' "$stem.relocations.txt"; then
    reloc=fail
  fi
  if [ "$case_name" = direct_call_argument ] &&
     ! reloc_refs_symbol "$stem.relocations.txt" 'R_X86_64_PLT32' f; then
    reloc=fail
  fi
  if ! reloc_refs_symbol "$stem.relocations.txt" \
       'R_X86_64_(REX_GOTPCRELX|GOTPCRELX|GOTPCREL|32|32S)' f; then
    reloc=fail
  fi
  if grep -qE 'f\.c99if' "$stem.disassembly.txt"; then
    disasm=fail
  fi
  if ! grep -qE 'excluded: address-taken' "$stem.compile.log"; then
    diag=fail
  fi

  link_lld -o "$stem.exe" "$stem.start.o" "$stem.candidate.o" \
    "$stem.provider.o" >"$stem.link.log" 2>&1
  readelf -sW "$stem.exe" >"$stem.final-symbols.txt"
  dump_arm "$stem.exe" >"$stem.final-disassembly.txt"
  local runtime_exit
  runtime_exit="$(run_qemu "$stem.exe" "$stem.run.log")"
  [ "$runtime_exit" -eq 0 ] || runtime=fail

  if [ "$sym" = fail ] || [ "$reloc" = fail ] || [ "$disasm" = fail ] ||
     [ "$runtime" = fail ] || [ "$diag" = fail ]; then
    detail=evidence_mismatch
    record "$case_name" "$compiler" "$opt" fail "$sym" "$reloc" \
      "$disasm" "$runtime" "$diag" "$detail"
  else
    record "$case_name" "$compiler" "$opt" pass "$sym" "$reloc" \
      "$disasm" "$runtime" "$diag" "$detail"
  fi
}

for compiler in gcc clang; do
  for opt in O0 O2 Os; do
    run_address_case "$compiler" direct_call_argument direct_provider \
      start_direct "$opt"
    run_address_case "$compiler" generic_duplicate generic_provider \
      start_generic "$opt"
  done
done

for compiler in gcc clang; do
  for case_name in unreferenced vla_conditional_false vla_choose_false; do
    stem="$RESULTS/$compiler.$case_name.O0"
    compile_arm "$compiler" -std=gnu11 -O0 -fno-inline \
      -fc99-inline-fallback -Wc99-inline-fallback -c \
      "$CASES/$case_name.c" -o "$stem.o" >"$stem.compile.log" 2>&1
    readelf -sW "$stem.o" >"$stem.symbols.txt"
    readelf -rW "$stem.o" >"$stem.relocations.txt"
    dump_arm "$stem.o" >"$stem.disassembly.txt"
    sym=pass
    reloc=pass
    disasm=pass
    diag=pass
    [ "$(count_symbol "$stem.symbols.txt" f)" -eq 0 ] || sym=fail
    [ "$(count_symbol "$stem.symbols.txt" f.c99if)" -eq 0 ] || sym=fail
    grep -qE '(^|[^.])f(\.c99if)?$' "$stem.relocations.txt" && reloc=fail || true
    grep -qE 'f\.c99if' "$stem.disassembly.txt" && disasm=fail || true
    grep -qE 'C99 inline|c99-inline-fallback' "$stem.compile.log" && diag=fail || true
    status=pass
    detail=not_emitted
    for value in "$sym" "$reloc" "$disasm" "$diag"; do
      [ "$value" = pass ] || { status=fail; detail=evidence_mismatch; }
    done
    record "$case_name" "$compiler" O0 "$status" "$sym" "$reloc" \
      "$disasm" na "$diag" "$detail"
  done
done

for compiler in gcc clang; do
  for case_name in order_before order_after order_extern_before; do
    stem="$RESULTS/$compiler.$case_name"
    compile_arm "$compiler" -std=gnu11 -O0 -fno-inline \
      -fc99-inline-fallback -Wc99-inline-fallback -c \
      "$CASES/$case_name.c" -o "$stem.o" >"$stem.compile.log" 2>&1
    readelf -sW "$stem.o" >"$stem.symbols.txt"
    readelf -rW "$stem.o" >"$stem.relocations.txt"
    dump_arm "$stem.o" >"$stem.disassembly.txt"
    sym=pass
    diag=pass
    if [ "$(awk '$4 == "FUNC" && $5 == "GLOBAL" && $6 == "DEFAULT" && \
       $7 != "UND" && $8 == "f" {n++} END {print n+0}' \
       "$stem.symbols.txt")" -ne 1 ] ||
       [ "$(count_symbol "$stem.symbols.txt" f.c99if)" -ne 0 ]; then
      sym=fail
    fi
    grep -qE 'C99 inline|c99-inline-fallback' "$stem.compile.log" && diag=fail || true
    status=pass
    [ "$sym" = pass ] && [ "$diag" = pass ] || status=fail
    record "r3_$case_name" "$compiler" O0 "$status" "$sym" pass pass na \
      "$diag" global_default_f
  done
done

for compiler in gcc clang; do
  stem="$RESULTS/$compiler.main_normal"
  compile_arm "$compiler" -std=gnu11 -O0 -fno-inline \
    -fc99-inline-fallback -Wc99-inline-fallback -c \
    "$CASES/main_normal.c" -o "$stem.o" >"$stem.compile.log" 2>&1
  readelf -sW "$stem.o" >"$stem.symbols.txt"
  sym=pass
  diag=pass
  if [ "$(awk '$4 == "FUNC" && $5 == "GLOBAL" && $6 == "DEFAULT" && \
     $7 != "UND" && $8 == "main" {n++} END {print n+0}' \
     "$stem.symbols.txt")" -ne 1 ] ||
     [ "$(count_symbol "$stem.symbols.txt" main.c99if)" -ne 0 ]; then
    sym=fail
  fi
  grep -qE 'C99 inline|c99-inline-fallback' "$stem.compile.log" && diag=fail || true
  status=pass
  [ "$sym" = pass ] && [ "$diag" = pass ] || status=fail
  record main_normal "$compiler" O0 "$status" "$sym" na na na "$diag" \
    explicit_main_exclusion
done

for compiler in gcc clang; do
  for case_name in main_plain main_recursive; do
    stem="$RESULTS/$compiler.$case_name"
    set +e
    compile_arm "$compiler" -std=gnu11 -O0 -fno-inline \
      -fc99-inline-fallback -Wc99-inline-fallback -c \
      "$CASES/$case_name.c" -o "$stem.o" >"$stem.compile.log" 2>&1
    rc=$?
    set -e
    diag=pass
    grep -qE 'C99 inline|c99-inline-fallback' "$stem.compile.log" && diag=fail || true
    if [ "$compiler" = clang ]; then
      [ "$rc" -ne 0 ] && grep -qE "main.*not allowed.*inline" \
        "$stem.compile.log" || diag=fail
      detail=spec_conflict_clang_rejects_inline_main
    else
      [ "$rc" -eq 0 ] && grep -qE "cannot inline function.*main" \
        "$stem.compile.log" || diag=fail
      detail=spec_conflict_gcc_does_not_emit_inline_main
    fi
    status=record
    [ "$diag" = pass ] || status=fail
    record "$case_name" "$compiler" O0 "$status" na na na na "$diag" "$detail"
  done
done

stem="$RESULTS/clang.asm_collision"
set +e
clang_r7 -std=gnu11 -O0 -fno-inline -fc99-inline-fallback \
  -Wc99-inline-fallback -c "$CASES/asm_collision.c" -o "$stem.o" \
  >"$stem.compile.log" 2>&1
collision_rc=$?
set -e
diag=pass
[ "$collision_rc" -ne 0 ] || diag=fail
grep -qE 'cannot emit C99 inline fallback.*f.*symbol f\.c99if already exists' \
  "$stem.compile.log" || diag=fail
grep -qE 'f\.c99if\.1' "$stem.compile.log" && diag=fail || true
[ ! -e "$stem.o" ] || diag=fail
status=pass
[ "$diag" = pass ] || status=fail
record asm_collision clang O0 "$status" na na na na "$diag" \
  hard_error_no_numeric_suffix

for compiler in gcc clang; do
  stem="$RESULTS/$compiler.constructor_address"
  compile_arm "$compiler" -std=gnu11 -O0 -fno-inline \
    -fc99-inline-fallback -Wc99-inline-fallback -c \
    "$CASES/constructor_address_call.c" -o "$stem.o" \
    >"$stem.compile.log" 2>&1
  readelf -sW "$stem.o" >"$stem.symbols.txt"
  diag=pass
  grep -qE 'excluded: constructor,address-taken' "$stem.compile.log" || diag=fail
  status=pass
  [ "$diag" = pass ] || status=fail
  record constructor_address "$compiler" O0 "$status" pass na na na "$diag" \
    ordered_reason_parity
done

for compiler in gcc clang; do
  stem="$RESULTS/$compiler.sizeof_warning"
  compile_arm "$compiler" -std=gnu11 -O0 -c \
    "$CASES/sizeof_warning.c" -o "$stem.baseline.o" \
    >"$stem.baseline.log" 2>&1
  compile_arm "$compiler" -std=gnu11 -O0 -Wc99-inline-fallback -c \
    "$CASES/sizeof_warning.c" -o "$stem.o" >"$stem.compile.log" 2>&1
  readelf -sW "$stem.o" >"$stem.symbols.txt"
  readelf -rW "$stem.o" >"$stem.relocations.txt"
  sha256sum "$stem.baseline.o" "$stem.o" >"$stem.sha256.txt"
  sym=pass
  reloc=pass
  disasm=pass
  diag=pass
  [ "$(count_symbol "$stem.symbols.txt" f)" -eq 0 ] || sym=fail
  [ "$(count_symbol "$stem.symbols.txt" f.c99if)" -eq 0 ] || sym=fail
  awk '$NF == "f" || $NF == "f.c99if" {found=1} END {exit !found}' \
    "$stem.relocations.txt" && reloc=fail || true
  cmp -s "$stem.baseline.o" "$stem.o" || disasm=fail
  [ ! -s "$stem.compile.log" ] || diag=fail
  status=pass
  [ "$sym" = pass ] && [ "$reloc" = pass ] && [ "$disasm" = pass ] &&
    [ "$diag" = pass ] || status=fail
  record sizeof_warning_only "$compiler" O0 "$status" "$sym" "$reloc" \
    "$disasm" na "$diag" pure_warning_byte_identical
done

for compiler in gcc clang; do
  stem="$RESULTS/$compiler.alias_exclusion"
  compile_arm "$compiler" -std=gnu11 -O0 -fno-inline \
    -fc99-inline-fallback -Wc99-inline-fallback -c \
    "$CASES/alias_exclusion.c" -o "$stem.o" >"$stem.compile.log" 2>&1
  readelf -sW "$stem.o" >"$stem.symbols.txt"
  sym=pass
  [ "$(count_symbol "$stem.symbols.txt" f.c99if)" -eq 0 ] || sym=fail
  status=pass
  [ "$sym" = pass ] || status=fail
  record alias_non_candidate "$compiler" O0 "$status" "$sym" na na na pass \
    alias_definition_not_rewritten
done

if grep -qE ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
