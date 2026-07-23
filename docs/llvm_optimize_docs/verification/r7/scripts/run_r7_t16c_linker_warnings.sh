#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
R5="$(dirname "$ROOT")/codex-verification-r5-results-20260722"
OUT="$ROOT/artifacts/r7-t16c-linker-warnings"
CASES="$OUT/cases"
GCC="$ROOT/builds/gcc-r7-compiler/xgcc"
GCC_R7="$ROOT/builds/gcc-r7-compiler"
GCC_BUILD="$R5/builds/gcc-r5-build-2/gcc"
GCC_TOOLS="$R5/artifacts/r5-gcc-binutils"
CLANG="$ROOT/builds/llvm-r7-build/bin/clang"
TARGET=armv7l-tizen-linux-gnueabi
SYSROOT=/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.armv7l.0
HOSTROOT=/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.x86_64.0
TOOLROOT=/home/linhao/GBS-ROOT-TOOLCHAIN-GCC-R4-20260714/local/BUILD-ROOTS/scratch.x86_64.0
QEMU="$HOSTROOT/usr/bin/qemu-arm-static"
LLD="$SYSROOT/usr/bin/ld.lld"
BFD="$TOOLROOT/usr/bin/$TARGET-ld"
AR=/usr/bin/ar
OBJDUMP="$TOOLROOT/usr/bin/$TARGET-objdump"
TOOL_LIB="$TOOLROOT/usr/lib64"

mkdir -p "$CASES"

gcc_r7() {
  LD_LIBRARY_PATH="$TOOL_LIB${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    "$GCC" -B"$GCC_R7/" -B"$GCC_TOOLS/" -B"$GCC_BUILD/" "$@"
}

clang_r7() {
  "$CLANG" --target="$TARGET" --sysroot="$SYSROOT" -marm "$@"
}

gnu_tool() {
  LD_LIBRARY_PATH="$TOOL_LIB${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" "$@"
}

cat >"$CASES/archive.c" <<'EOF'
inline int f(int x) { return x + 1; }
int call_archive(int x) { return f(x); }
EOF

cat >"$CASES/main_unit.c" <<'EOF'
inline int f(int x) { return x + 1; }
int call_main(int x) { return f(x); }
EOF

cat >"$CASES/start.S" <<'EOF'
.syntax unified
.text
.global _start
.type _start,%function
_start:
  mov r0, #1
  bl call_main
  mov r4, r0
  mov r0, #1
  bl call_archive
  add r0, r0, r4
  cmp r0, #4
  moveq r0, #0
  movne r0, #1
  mov r7, #1
  svc #0
.size _start, .-_start
.section .note.GNU-stack,"",%progbits
EOF

clang_r7 -c "$CASES/start.S" -o "$OUT/start.o"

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
  compile_unit "$archive_compiler" "$CASES/archive.c" "$base.archive.o" \
    "$base.archive.log"
  compile_unit "$main_compiler" "$CASES/main_unit.c" "$base.main.o" \
    "$base.main.log"
  "$AR" rcs "$base.a" "$base.archive.o"

  for linker in bfd lld; do
    stem="$base.$linker"
    if [ "$linker" = bfd ]; then
      set +e
      gnu_tool "$BFD" -m armelf_linux_eabi -e _start -o "$stem.exe" \
        "$OUT/start.o" "$base.main.o" "$base.a" >"$stem.link.log" 2>&1
      link_exit=$?
      set -e
    else
      set +e
      "$QEMU" -L "$SYSROOT" "$LLD" -m armelf_linux_eabi -e _start \
        -o "$stem.exe" "$OUT/start.o" "$base.main.o" "$base.a" \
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
    gnu_tool "$OBJDUMP" -dr "$stem.exe" >"$stem.disasm.txt"
    c99if_link_diagnostics="$( \
      (rg -i -c '(warning|error).*c99if|c99if.*(warning|error)' \
        "$stem.link.log" || true) | awk '{n += $1} END {print n+0}')"
    total_link_diagnostics="$( \
      (rg -i -c 'warning|error' "$stem.link.log" || true) | \
        awk '{n += $1} END {print n+0}')"
    c99if_symbols="$(awk '$8 == "f.c99if" {n++} END {print n+0}' \
      "$stem.symbols.txt")"

    set +e
    "$QEMU" -L "$SYSROOT" "$stem.exe" >"$stem.run.log" 2>&1
    runtime_exit=$?
    set -e

    symbol_evidence=pass
    disasm_evidence=pass
    runtime_evidence=pass
    negative_evidence=pass
    [ "$c99if_symbols" -ge 1 ] || symbol_evidence=fail
    rg -q '<f\.c99if>' "$stem.disasm.txt" || disasm_evidence=fail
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

if rg -q ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
