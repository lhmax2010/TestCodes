#!/usr/bin/env bash
# Ported from docs/llvm_optimize_docs/verification/r7/scripts/run_r7_baseline_differences.sh
# 移植映射（详见 tests/README.md）：
#   ARM→x86_64 原生（--target/--sysroot/-marm 删除）；qemu→原生执行；
#   交叉 objdump→宿主 objdump；GBS ld.lld→build/llvm-r6/bin/ld.lld（-m armelf_linux_eabi 删除）；
#   直呼重定位 R_ARM_(CALL|JUMP24) f$ → R_X86_64_PLT32 f（容忍 objdump 的 -0x<addend> 尾缀，
#   且行尾锚定防 f 误匹配 f.c99if）；rg→grep -E（宿主无 rg）；
#   cases 由脚本 heredoc 生成改为 tests/fixtures 静态 fixtures（内容与冻结
#   artifacts/r7-baseline-differences/cases 逐字一致，已校验）；
#   ARM start_gcc/start_clang.S → tests/fixtures/bd_start_*_x86_64.S
#   （期望返回值 11/2 与目标无关，未变）。provider.o 落 tests/results（原落 artifacts）。
# GCC_BUILD/GCC_TOOLS/TOOLROOT/SYSROOT/QEMU 等 ARM 专用路径无 x86_64 对应物，删除；
# GCC/CLANG/LLD 保留环境变量接口，默认指向 tests/wrappers 与本构建 ld.lld。
# 断言格数（4 格 record 行）与判定逻辑逐格保留。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/r7-baseline-differences"
FIXTURES="$WS/tests/fixtures"
GCC="${GCC:-$WS/tests/wrappers/gcc.sh}"
CLANG="${CLANG:-$WS/tests/wrappers/clang.sh}"
LLD="${LLD:-$WS/build/llvm-r6/bin/ld.lld}"
OBJDUMP=objdump

mkdir -p "$OUT"

gcc_r7() { "$GCC" "$@"; }
clang_r7() { "$CLANG" "$@"; }
dump_arm() { "$OBJDUMP" -dr "$1"; }   # 名称保留自原 runner（宿主 objdump）

# 与原 runner 一致：provider 固定用 clang 编译（不带 fallback 开关）
clang_r7 -std=gnu11 -O0 -fno-inline -c "$FIXTURES/provider.c" \
  -o "$OUT/provider.o" >"$OUT/provider.compile.log" 2>&1

printf '%s\n' \
  'case,compiler,classification,expected,status,c99if_defs,original_und,call_binding,runtime_exit,symbol_evidence,disasm_evidence,runtime_evidence,diagnostic_evidence,detail' \
  >"$OUT/assertions.csv"

for case_name in void_expr dead_if; do
  for compiler in gcc clang; do
    stem="$OUT/$compiler.$case_name"
    if [ "$compiler" = gcc ]; then
      expected=exit_external
      gcc_r7 -std=gnu11 -O0 -fno-inline -fc99-inline-fallback \
        -Wc99-inline-fallback -c "$FIXTURES/$case_name.c" -o "$stem.o" \
        >"$stem.compile.log" 2>&1
    else
      expected=rewrite_fallback
      clang_r7 -std=gnu11 -O0 -fno-inline -fc99-inline-fallback \
        -Wc99-inline-fallback -c "$FIXTURES/$case_name.c" -o "$stem.o" \
        >"$stem.compile.log" 2>&1
    fi

    # 与原 runner 一致：两个 stub 都用 clang 汇编
    clang_r7 -c "$FIXTURES/bd_start_${compiler}_x86_64.S" -o "$stem.start.o" \
      >"$stem.start.log" 2>&1
    "$LLD" -e _start -o "$stem.exe" "$stem.start.o" "$stem.o" \
      "$OUT/provider.o" >"$stem.link.log" 2>&1

    readelf -sW "$stem.o" >"$stem.symbols.txt"
    readelf -sW "$stem.exe" >"$stem.final-symbols.txt"
    dump_arm "$stem.o" >"$stem.disasm.txt"
    dump_arm "$stem.exe" >"$stem.final-disasm.txt"

    c99if_defs="$(awk '$4 == "FUNC" && $7 != "UND" && $8 == "f.c99if" {n++} END {print n+0}' "$stem.symbols.txt")"
    original_und="$(awk '$7 == "UND" && $8 == "f" {n++} END {print n+0}' "$stem.symbols.txt")"
    call_binding=missing
    grep -qE 'f\.c99if' "$stem.disasm.txt" && call_binding=c99if || true
    if grep -qE 'R_X86_64_PLT32[[:space:]]+f([+-]0x[0-9a-f]+)?$' "$stem.disasm.txt"; then
      call_binding=external_f
    fi

    set +e
    "$stem.exe" >"$stem.run.log" 2>&1
    runtime_exit=$?
    set -e

    symbol_evidence=pass
    disasm_evidence=pass
    runtime_evidence=pass
    diagnostic_evidence=pass
    if [ "$compiler" = gcc ]; then
      [ "$c99if_defs" -eq 0 ] && [ "$original_und" -eq 1 ] || symbol_evidence=fail
      [ "$call_binding" = external_f ] || disasm_evidence=fail
      grep -qE 'excluded: address-taken' "$stem.compile.log" || diagnostic_evidence=fail
    else
      [ "$c99if_defs" -eq 1 ] && [ "$original_und" -eq 0 ] || symbol_evidence=fail
      [ "$call_binding" = c99if ] || disasm_evidence=fail
      grep -qE 'emitted a renamed fallback external definition' "$stem.compile.log" || diagnostic_evidence=fail
    fi
    [ "$runtime_exit" -eq 0 ] || runtime_evidence=fail

    status=pass
    detail=expected_archived_divergence
    for evidence in "$symbol_evidence" "$disasm_evidence" \
        "$runtime_evidence" "$diagnostic_evidence"; do
      if [ "$evidence" = fail ]; then
        status=fail
        detail=archived_value_mismatch
      fi
    done

    printf '%s,%s,record,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' \
      "$case_name" "$compiler" "$expected" "$status" "$c99if_defs" \
      "$original_und" "$call_binding" "$runtime_exit" "$symbol_evidence" \
      "$disasm_evidence" "$runtime_evidence" "$diagnostic_evidence" "$detail" \
      >>"$OUT/assertions.csv"
  done
done

if grep -qE ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
