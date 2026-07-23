#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
R5="$(dirname "$ROOT")/codex-verification-r5-results-20260722"
OUT="$ROOT/artifacts/r7-baseline-differences"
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

dump_arm() {
  LD_LIBRARY_PATH="$TOOL_LIB${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    "$OBJDUMP" -dr "$1"
}

cat >"$CASES/void_expr.c" <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) {
  (void)f;
  return f(x);
}
EOF

cat >"$CASES/dead_if.c" <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) {
  if (0) {
    int (*p)(int) = f;
    return p(x);
  }
  return f(x);
}
EOF

cat >"$CASES/provider.c" <<'EOF'
int f(int x) { return x + 10; }
EOF

cat >"$CASES/start_gcc.S" <<'EOF'
.syntax unified
.text
.global _start
.type _start,%function
_start:
  mov r0, #1
  bl call
  cmp r0, #11
  moveq r0, #0
  movne r0, #1
  mov r7, #1
  svc #0
.size _start, .-_start
EOF

cat >"$CASES/start_clang.S" <<'EOF'
.syntax unified
.text
.global _start
.type _start,%function
_start:
  mov r0, #1
  bl call
  cmp r0, #2
  moveq r0, #0
  movne r0, #1
  mov r7, #1
  svc #0
.size _start, .-_start
EOF

clang_r7 -std=gnu11 -O0 -fno-inline -c "$CASES/provider.c" \
  -o "$OUT/provider.o"

printf '%s\n' \
  'case,compiler,classification,expected,status,c99if_defs,original_und,call_binding,runtime_exit,symbol_evidence,disasm_evidence,runtime_evidence,diagnostic_evidence,detail' \
  >"$OUT/assertions.csv"

for case_name in void_expr dead_if; do
  for compiler in gcc clang; do
    stem="$OUT/$compiler.$case_name"
    if [ "$compiler" = gcc ]; then
      expected=exit_external
      gcc_r7 -std=gnu11 -O0 -fno-inline -fc99-inline-fallback \
        -Wc99-inline-fallback -c "$CASES/$case_name.c" -o "$stem.o" \
        >"$stem.compile.log" 2>&1
    else
      expected=rewrite_fallback
      clang_r7 -std=gnu11 -O0 -fno-inline -fc99-inline-fallback \
        -Wc99-inline-fallback -c "$CASES/$case_name.c" -o "$stem.o" \
        >"$stem.compile.log" 2>&1
    fi

    clang_r7 -c "$CASES/start_$compiler.S" -o "$stem.start.o"
    "$QEMU" -L "$SYSROOT" "$LLD" -m armelf_linux_eabi -e _start \
      -o "$stem.exe" "$stem.start.o" "$stem.o" "$OUT/provider.o" \
      >"$stem.link.log" 2>&1

    readelf -sW "$stem.o" >"$stem.symbols.txt"
    readelf -sW "$stem.exe" >"$stem.final-symbols.txt"
    dump_arm "$stem.o" >"$stem.disasm.txt"
    dump_arm "$stem.exe" >"$stem.final-disasm.txt"

    c99if_defs="$(awk '$4 == "FUNC" && $7 != "UND" && $8 == "f.c99if" {n++} END {print n+0}' "$stem.symbols.txt")"
    original_und="$(awk '$7 == "UND" && $8 == "f" {n++} END {print n+0}' "$stem.symbols.txt")"
    call_binding=missing
    rg -q 'f\.c99if' "$stem.disasm.txt" && call_binding=c99if
    if rg -q 'R_ARM_(CALL|JUMP24)[[:space:]]+f$' "$stem.disasm.txt"; then
      call_binding=external_f
    fi

    set +e
    "$QEMU" -L "$SYSROOT" "$stem.exe" >"$stem.run.log" 2>&1
    runtime_exit=$?
    set -e

    symbol_evidence=pass
    disasm_evidence=pass
    runtime_evidence=pass
    diagnostic_evidence=pass
    if [ "$compiler" = gcc ]; then
      [ "$c99if_defs" -eq 0 ] && [ "$original_und" -eq 1 ] || symbol_evidence=fail
      [ "$call_binding" = external_f ] || disasm_evidence=fail
      rg -q 'excluded: address-taken' "$stem.compile.log" || diagnostic_evidence=fail
    else
      [ "$c99if_defs" -eq 1 ] && [ "$original_und" -eq 0 ] || symbol_evidence=fail
      [ "$call_binding" = c99if ] || disasm_evidence=fail
      rg -q 'emitted a renamed fallback external definition' "$stem.compile.log" || diagnostic_evidence=fail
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

if rg -q ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
