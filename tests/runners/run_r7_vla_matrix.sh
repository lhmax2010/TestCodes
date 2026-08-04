#!/usr/bin/env bash
# Ported from docs/llvm_optimize_docs/verification/r7/scripts/run_r7_vla_matrix.sh
# 移植映射（详见 tests/README.md）：
#   ARM→x86_64 原生（--target/--sysroot/-marm 删除）；qemu→原生执行；
#   交叉 objdump→宿主 objdump；GBS ld.lld→build/llvm-r6/bin/ld.lld（-m armelf_linux_eabi 删除）；
#   汇编证据绑定正则 ARM (bl|b|.word|.long) f → x86_64 (call|callq|jmp|jmpq|.quad|.long) f；
#   rg→grep -E（宿主无 rg）；cases 由脚本 heredoc 生成改为 tests/fixtures 静态 fixtures
#   （内容与冻结 artifacts/r7-vla-matrix/cases 逐字一致，已校验）；
#   ARM start_*.S → tests/fixtures/vla_start_*_x86_64.S。
# 语义注意：start_sizeof_fixed 期望 probe()==6（sizeof(&f)=4+f(1)=2）在 x86_64
#   改为 probe()==10（sizeof(&f)=8+2），已在 stub 头注记；其余期望值与目标无关。
# GCC_BUILD/GCC_TOOLS/TOOLROOT/SYSROOT/QEMU 等 ARM 专用路径无 x86_64 对应物，删除；
# GCC/CLANG/LLD 保留环境变量接口，默认指向 tests/wrappers 与本构建 ld.lld。
# 断言格数（48 格 assertions.csv + 16 格 semantic-16.csv）与判定逻辑逐格保留。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/r7-vla-matrix"
FIXTURES="$WS/tests/fixtures"
GCC="${GCC:-$WS/tests/wrappers/gcc.sh}"
CLANG="${CLANG:-$WS/tests/wrappers/clang.sh}"
LLD="${LLD:-$WS/build/llvm-r6/bin/ld.lld}"
OBJDUMP=objdump

mkdir -p "$OUT"

gcc_r7() { "$GCC" "$@"; }
clang_r7() { "$CLANG" "$@"; }
dump_arm() { "$OBJDUMP" -dr "$1"; }   # 名称保留自原 runner（宿主 objdump）

printf '%s\n' \
  'compiler,case,opt,lto,expected,status,c99if_symbols,f_symbols,asm_binding,runtime_exit,symbol_evidence,disasm_evidence,runtime_evidence,detail' \
  >"$OUT/assertions.csv"

for compiler in gcc clang; do
  for case_name in sizeof_vla typeof_vla sizeof_fixed typeof_fixed; do
    case "$case_name" in
      sizeof_vla|typeof_vla) expected=exit ;;
      *) expected=fallback ;;
    esac
    for opt in O0 O2 Os; do
      for lto in nonlto lto; do
        stem="$OUT/$compiler.$case_name.$opt.$lto"
        lto_flags=()
        [ "$lto" = lto ] && lto_flags=(-flto)
        common=(-std=gnu11 "-$opt" -fno-inline -fc99-inline-fallback)
        status=pass
        detail=ok
        start_case="$case_name"
        [ "$expected" = exit ] && start_case=vla
        gcc_retain=()
        lld_retain=()
        if [ "$expected" = fallback ]; then
          gcc_retain=(-Wl,-u,f.c99if)
          lld_retain=(-u f.c99if)
        fi

        if [ "$compiler" = gcc ]; then
          gcc_r7 "${common[@]}" "${lto_flags[@]}" -c \
            "$FIXTURES/$case_name.c" -o "$stem.candidate.o" \
            >"$stem.compile.log" 2>&1
          gcc_r7 -c "$FIXTURES/vla_start_${start_case}_x86_64.S" \
            -o "$stem.start.o" >"$stem.start.log" 2>&1
          objects=("$stem.start.o" "$stem.candidate.o")
          if [ "$expected" = exit ]; then
            gcc_r7 -std=gnu11 "-$opt" -fno-inline "${lto_flags[@]}" -c \
              "$FIXTURES/r3_provider.c" -o "$stem.provider.o" \
              >"$stem.provider.log" 2>&1
            objects+=("$stem.provider.o")
          fi
          gcc_r7 -nostdlib "${lto_flags[@]}" -fno-inline -Wl,-e,_start \
            "${gcc_retain[@]}" "${objects[@]}" -o "$stem.exe" \
            >"$stem.link.log" 2>&1
          gcc_r7 "${common[@]}" -S "$FIXTURES/$case_name.c" \
            -o "$stem.evidence.s" >"$stem.asm.log" 2>&1
        else
          clang_r7 "${common[@]}" "${lto_flags[@]}" -c \
            "$FIXTURES/$case_name.c" -o "$stem.candidate.o" \
            >"$stem.compile.log" 2>&1
          clang_r7 -c "$FIXTURES/vla_start_${start_case}_x86_64.S" \
            -o "$stem.start.o" >"$stem.start.log" 2>&1
          objects=("$stem.start.o" "$stem.candidate.o")
          if [ "$expected" = exit ]; then
            clang_r7 -std=gnu11 "-$opt" -fno-inline "${lto_flags[@]}" -c \
              "$FIXTURES/r3_provider.c" -o "$stem.provider.o" \
              >"$stem.provider.log" 2>&1
            objects+=("$stem.provider.o")
          fi
          "$LLD" -e _start "${lld_retain[@]}" -o "$stem.exe" \
            "${objects[@]}" >"$stem.link.log" 2>&1
          clang_r7 "${common[@]}" -S "$FIXTURES/$case_name.c" \
            -o "$stem.evidence.s" >"$stem.asm.log" 2>&1
        fi

        readelf -sW "$stem.exe" >"$stem.symbols.txt"
        dump_arm "$stem.exe" >"$stem.disasm.txt"
        c99if_symbols="$(awk '$8 ~ /\.c99if$/ {n++} END {print n+0}' "$stem.symbols.txt")"
        f_symbols="$(awk '$8 == "f" {n++} END {print n+0}' "$stem.symbols.txt")"
        asm_binding=missing
        if grep -qE '(^|[[:space:]])(callq?|jmpq?|\.quad|\.long)[[:space:]]+f([(@[:space:]]|$)' "$stem.evidence.s"; then
          asm_binding=external_f
        fi
        if grep -qE 'f\.c99if' "$stem.evidence.s"; then
          asm_binding=c99if
        fi

        set +e
        "$stem.exe" >"$stem.run.log" 2>&1
        runtime_exit=$?
        set -e

        symbol_evidence=pass
        disasm_evidence=pass
        runtime_evidence=pass
        if [ "$expected" = exit ]; then
          [ "$c99if_symbols" -eq 0 ] || symbol_evidence=fail
          [ "$f_symbols" -ge 1 ] || symbol_evidence=fail
          [ "$asm_binding" = external_f ] || disasm_evidence=fail
        else
          [ "$c99if_symbols" -ge 1 ] || symbol_evidence=fail
          [ "$asm_binding" = c99if ] || disasm_evidence=fail
        fi
        [ "$runtime_exit" -eq 0 ] || runtime_evidence=fail
        if [ "$symbol_evidence" = fail ] || [ "$disasm_evidence" = fail ] || \
           [ "$runtime_evidence" = fail ]; then
          status=fail
          detail=evidence_mismatch
        fi

        printf '%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' \
          "$compiler" "$case_name" "$opt" "$lto" "$expected" "$status" \
          "$c99if_symbols" "$f_symbols" "$asm_binding" "$runtime_exit" \
          "$symbol_evidence" "$disasm_evidence" "$runtime_evidence" "$detail" \
          >>"$OUT/assertions.csv"
      done
    done
  done
done

printf '%s\n' 'compiler,case,expected,status,c99if_defs,original_und,detail' \
  >"$OUT/semantic-16.csv"

for compiler in gcc clang; do
  for case_name in sizeof_fixed typeof_fixed generic_selected_call \
      generic_unselected_address generic_default_first \
      constant_false_address generic_selected_address runtime_address; do
    expected=fallback
    case "$case_name" in
      generic_selected_address|runtime_address) expected=exit ;;
    esac
    stem="$OUT/semantic.$compiler.$case_name"
    if [ "$compiler" = gcc ]; then
      gcc_r7 -std=gnu11 -O0 -fno-inline -fc99-inline-fallback -c \
        "$FIXTURES/$case_name.c" -o "$stem.o" >"$stem.log" 2>&1
    else
      clang_r7 -std=gnu11 -O0 -fno-inline -fc99-inline-fallback -c \
        "$FIXTURES/$case_name.c" -o "$stem.o" >"$stem.log" 2>&1
    fi
    readelf -sW "$stem.o" >"$stem.symbols.txt"
    c99if_defs="$(awk '$4 == "FUNC" && $7 != "UND" && $8 == "f.c99if" {n++} END {print n+0}' "$stem.symbols.txt")"
    original_und="$(awk '$7 == "UND" && $8 == "f" {n++} END {print n+0}' "$stem.symbols.txt")"
    status=pass
    detail=ok
    if [ "$expected" = fallback ]; then
      [ "$c99if_defs" -eq 1 ] && [ "$original_und" -eq 0 ] || \
        { status=fail; detail=fallback_mismatch; }
    else
      [ "$c99if_defs" -eq 0 ] && [ "$original_und" -eq 1 ] || \
        { status=fail; detail=exit_mismatch; }
    fi
    printf '%s,%s,%s,%s,%s,%s,%s\n' "$compiler" "$case_name" \
      "$expected" "$status" "$c99if_defs" "$original_und" "$detail" \
      >>"$OUT/semantic-16.csv"
  done
done

if grep -qE ',fail,' "$OUT/assertions.csv" "$OUT/semantic-16.csv"; then
  exit 1
fi
