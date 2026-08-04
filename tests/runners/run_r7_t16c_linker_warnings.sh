#!/usr/bin/env bash
# Ported from docs/llvm_optimize_docs/verification/r7/scripts/run_r7_t16c_linker_warnings.sh
# 移植映射（详见 tests/README.md）：
#   armv7l-tizen + GBS sysroot → 宿主 x86_64 原生（--target/--sysroot/-marm 去除）；
#   qemu-arm-static 运行 ld.lld 与 exe → 原生执行；
#   sysroot ld.lld → build/llvm-r6/bin/ld.lld；
#   交叉 bfd（-m armelf_linux_eabi）→ /usr/bin/ld（默认 elf_x86_64，-m 去除）；
#   交叉 objdump → 宿主 objdump；gnu_tool 的 LD_LIBRARY_PATH 包装去除（本机构建无需）；
#   heredoc cases + ARM start.S → tests/fixtures/t16c_archive.c /
#   t16c_main_unit.c / t16c_start_x86_64.S（语义逐条对齐）；
#   rg → grep -E（-i/-c/-q 语义等价）。
# 断言格（2 编译方向 × 2 链接器 = 4 格）与判定逻辑逐格保留。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/r7-t16c-linker-warnings"
CASES="$WS/tests/fixtures"
GCC="$WS/tests/wrappers/gcc.sh"
CLANG="$WS/tests/wrappers/clang.sh"
LLD="$WS/build/llvm-r6/bin/ld.lld"
BFD=/usr/bin/ld
AR=/usr/bin/ar
OBJDUMP=objdump

mkdir -p "$OUT"

gcc_r7() { "$GCC" "$@"; }
clang_r7() { "$CLANG" "$@"; }

clang_r7 -c "$CASES/t16c_start_x86_64.S" -o "$OUT/start.o"

compile_unit() {
  local compiler="$1" source="$2" object="$3" log="$4"
  if [ "$compiler" = gcc ]; then
    gcc_r7 -std=gnu11 -O0 -fno-inline -fc99-inline-fallback \
      -c "$source" -o "$object" >"$log" 2>&1
  else
    clang_r7 -std=gnu11 -O0 -fno-inline -fc99-inline-fallback \
      -c "$source" -o "$object" >"$log" 2>&1
  fi
}

printf '%s\n' \
  'archive_compiler,main_compiler,linker,status,c99if_link_diagnostics,total_link_diagnostics,c99if_symbols,runtime_exit,symbol_evidence,disasm_evidence,runtime_evidence,negative_evidence,detail' \
  >"$OUT/assertions.csv"

for direction in gcc_archive clang_archive; do
  if [ "$direction" = gcc_archive ]; then
    archive_compiler=gcc
    main_compiler=clang
  else
    archive_compiler=clang
    main_compiler=gcc
  fi
  base="$OUT/$archive_compiler-archive.$main_compiler-main"
  compile_unit "$archive_compiler" "$CASES/t16c_archive.c" "$base.archive.o" \
    "$base.archive.log"
  compile_unit "$main_compiler" "$CASES/t16c_main_unit.c" "$base.main.o" \
    "$base.main.log"
  "$AR" rcs "$base.a" "$base.archive.o"

  for linker in bfd lld; do
    stem="$base.$linker"
    if [ "$linker" = bfd ]; then
      set +e
      "$BFD" -e _start -o "$stem.exe" \
        "$OUT/start.o" "$base.main.o" "$base.a" >"$stem.link.log" 2>&1
      link_exit=$?
      set -e
    else
      set +e
      "$LLD" -e _start -o "$stem.exe" "$OUT/start.o" "$base.main.o" "$base.a" \
        >"$stem.link.log" 2>&1
      link_exit=$?
      set -e
    fi

    status=pass
    detail=ok
    if [ "$link_exit" -ne 0 ]; then
      printf '%s,%s,%s,fail,na,na,0,na,fail,fail,fail,fail,link_failed\n' \
        "$archive_compiler" "$main_compiler" "$linker" \
        >>"$OUT/assertions.csv"
      continue
    fi

    readelf -sW "$stem.exe" >"$stem.symbols.txt"
    "$OBJDUMP" -dr "$stem.exe" >"$stem.disasm.txt"
    c99if_link_diagnostics="$( \
      (grep -ciE '(warning|error).*c99if|c99if.*(warning|error)' \
        "$stem.link.log" || true) | awk '{n += $1} END {print n+0}')"
    total_link_diagnostics="$( \
      (grep -ciE 'warning|error' "$stem.link.log" || true) | \
        awk '{n += $1} END {print n+0}')"
    c99if_symbols="$(awk '$8 == "f.c99if" {n++} END {print n+0}' \
      "$stem.symbols.txt")"

    set +e
    "$stem.exe" >"$stem.run.log" 2>&1
    runtime_exit=$?
    set -e

    symbol_evidence=pass
    disasm_evidence=pass
    runtime_evidence=pass
    negative_evidence=pass
    [ "$c99if_symbols" -ge 1 ] || symbol_evidence=fail
    grep -qE '<f\.c99if>' "$stem.disasm.txt" || disasm_evidence=fail
    [ "$runtime_exit" -eq 0 ] || runtime_evidence=fail
    [ "$c99if_link_diagnostics" -eq 0 ] || negative_evidence=fail
    for evidence in "$symbol_evidence" "$disasm_evidence" \
        "$runtime_evidence" "$negative_evidence"; do
      if [ "$evidence" = fail ]; then
        status=fail
        detail=t16c_mismatch
      fi
    done

    printf '%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' \
      "$archive_compiler" "$main_compiler" "$linker" "$status" \
      "$c99if_link_diagnostics" "$total_link_diagnostics" \
      "$c99if_symbols" "$runtime_exit" "$symbol_evidence" \
      "$disasm_evidence" "$runtime_evidence" "$negative_evidence" "$detail" \
      >>"$OUT/assertions.csv"
  done
done

if grep -qE ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
