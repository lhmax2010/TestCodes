#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
R5="$(dirname "$ROOT")/codex-verification-r5-results-20260722"
OUT="$ROOT/artifacts/r6-vla-matrix"
CASES="$OUT/cases"
GCC="$ROOT/builds/gcc-r6-compiler/xgcc"
GCC_R6="$ROOT/builds/gcc-r6-compiler"
GCC_BUILD="$R5/builds/gcc-r5-build-2/gcc"
GCC_TOOLS="$R5/artifacts/r5-gcc-binutils"
CLANG="$R5/builds/llvm-r5-build-3/bin/clang"
TARGET=armv7l-tizen-linux-gnueabi
SYSROOT=/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.armv7l.0
HOSTROOT=/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.x86_64.0
TOOLROOT=/home/linhao/GBS-ROOT-TOOLCHAIN-GCC-R4-20260714/local/BUILD-ROOTS/scratch.x86_64.0
QEMU="$HOSTROOT/usr/bin/qemu-arm-static"
LLD="$SYSROOT/usr/bin/ld.lld"
OBJDUMP="$TOOLROOT/usr/bin/$TARGET-objdump"
TOOL_LIB="$TOOLROOT/usr/lib64"

mkdir -p "$CASES"

gcc_r6() {
  LD_LIBRARY_PATH="$TOOL_LIB${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    "$GCC" -B"$GCC_R6/" -B"$GCC_TOOLS/" -B"$GCC_BUILD/" "$@"
}

clang_r5() {
  "$CLANG" --target="$TARGET" --sysroot="$SYSROOT" -marm "$@"
}

dump_arm() {
  LD_LIBRARY_PATH="$TOOL_LIB${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    "$OBJDUMP" -dr "$1"
}

cat >"$CASES/sizeof_vla.c" <<'EOF'
extern int consume(int (*)(int));
inline int f(int x) { return x + 1; }
int probe(void) {
  int n = sizeof(int[consume(f)]);
  return n + f(1);
}
EOF

cat >"$CASES/typeof_vla.c" <<'EOF'
extern int consume(int (*)(int));
inline int f(int x) { return x + 1; }
int probe(void) {
  __typeof__(int[consume(f)]) value;
  return sizeof(value) + f(1);
}
EOF

cat >"$CASES/sizeof_fixed.c" <<'EOF'
inline int f(int x) { return x + 1; }
int metadata(void) { return sizeof(&f); }
int probe(void) { return metadata() + f(1); }
EOF

cat >"$CASES/typeof_fixed.c" <<'EOF'
inline int f(int x) { return x + 1; }
__typeof__(f) *typed_function = (__typeof__(f) *)1;
int probe(void) { return f(1); }
EOF

cat >"$CASES/r3_provider.c" <<'EOF'
static int (*seen)(int) = (int (*)(int))1;
int f(int x) { return x + 10; }
int consume(int (*fn)(int)) {
  seen = fn;
  return 3;
}
int identity(void) { return seen == &f; }
EOF

cat >"$CASES/start_vla.S" <<'EOF'
.syntax unified
.text
.global _start
.type _start,%function
_start:
  bl probe
  cmp r0, #23
  bne .Lfail
  bl identity
  cmp r0, #1
  bne .Lfail
  mov r0, #0
  b .Lexit
.Lfail:
  mov r0, #1
.Lexit:
  mov r7, #1
  svc #0
.size _start, .-_start
EOF

cat >"$CASES/start_sizeof_fixed.S" <<'EOF'
.syntax unified
.text
.global _start
.type _start,%function
_start:
  bl probe
  cmp r0, #6
  moveq r0, #0
  movne r0, #1
  mov r7, #1
  svc #0
.size _start, .-_start
EOF

cat >"$CASES/start_typeof_fixed.S" <<'EOF'
.syntax unified
.text
.global _start
.type _start,%function
_start:
  bl probe
  cmp r0, #2
  moveq r0, #0
  movne r0, #1
  mov r7, #1
  svc #0
.size _start, .-_start
EOF

cat >"$CASES/generic_selected_call.c" <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { return _Generic(x, int: f(x), default: 0); }
EOF

cat >"$CASES/generic_unselected_address.c" <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { return _Generic(x, int: f(x), default: (int)(long)&f); }
EOF

cat >"$CASES/generic_default_first.c" <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { return _Generic(x, default: (int)(long)&f, int: f(x)); }
EOF

cat >"$CASES/generic_selected_address.c" <<'EOF'
inline int f(int x) { return x + 1; }
long chosen(void) { return _Generic(1, int: (long)&f, default: 0L); }
int call(int x) { return f(x); }
EOF

cat >"$CASES/constant_false_address.c" <<'EOF'
inline int f(int x) { return x + 1; }
int hidden(void) { return 0 ? (int)(long)&f : 0; }
int call(int x) { return f(x); }
EOF

cat >"$CASES/runtime_address.c" <<'EOF'
inline int f(int x) { return x + 1; }
void *address(void) { return (void *)&f; }
int call(int x) { return f(x); }
EOF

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
          gcc_r6 "${common[@]}" "${lto_flags[@]}" -c \
            "$CASES/$case_name.c" -o "$stem.candidate.o" \
            >"$stem.compile.log" 2>&1
          gcc_r6 -c "$CASES/start_${start_case}.S" -o "$stem.start.o" \
            >"$stem.start.log" 2>&1
          objects=("$stem.start.o" "$stem.candidate.o")
          if [ "$expected" = exit ]; then
            gcc_r6 -std=gnu11 "-$opt" -fno-inline "${lto_flags[@]}" -c \
              "$CASES/r3_provider.c" -o "$stem.provider.o" \
              >"$stem.provider.log" 2>&1
            objects+=("$stem.provider.o")
          fi
          gcc_r6 -nostdlib "${lto_flags[@]}" -fno-inline -Wl,-e,_start \
            "${gcc_retain[@]}" "${objects[@]}" -o "$stem.exe" \
            >"$stem.link.log" 2>&1
          gcc_r6 "${common[@]}" -S "$CASES/$case_name.c" \
            -o "$stem.evidence.s" >"$stem.asm.log" 2>&1
        else
          clang_r5 "${common[@]}" "${lto_flags[@]}" -c \
            "$CASES/$case_name.c" -o "$stem.candidate.o" \
            >"$stem.compile.log" 2>&1
          clang_r5 -c "$CASES/start_${start_case}.S" -o "$stem.start.o" \
            >"$stem.start.log" 2>&1
          objects=("$stem.start.o" "$stem.candidate.o")
          if [ "$expected" = exit ]; then
            clang_r5 -std=gnu11 "-$opt" -fno-inline "${lto_flags[@]}" -c \
              "$CASES/r3_provider.c" -o "$stem.provider.o" \
              >"$stem.provider.log" 2>&1
            objects+=("$stem.provider.o")
          fi
          "$QEMU" -L "$SYSROOT" "$LLD" -m armelf_linux_eabi -e _start \
            "${lld_retain[@]}" -o "$stem.exe" "${objects[@]}" \
            >"$stem.link.log" 2>&1
          clang_r5 "${common[@]}" -S "$CASES/$case_name.c" \
            -o "$stem.evidence.s" >"$stem.asm.log" 2>&1
        fi

        readelf -sW "$stem.exe" >"$stem.symbols.txt"
        dump_arm "$stem.exe" >"$stem.disasm.txt"
        c99if_symbols="$(awk '$8 ~ /\.c99if$/ {n++} END {print n+0}' "$stem.symbols.txt")"
        f_symbols="$(awk '$8 == "f" {n++} END {print n+0}' "$stem.symbols.txt")"
        asm_binding=missing
        if rg -q '(^|[[:space:]])(bl|b|\.word|\.long)[[:space:]]+f([(@[:space:]]|$)' "$stem.evidence.s"; then
          asm_binding=external_f
        fi
        if rg -q 'f\.c99if' "$stem.evidence.s"; then
          asm_binding=c99if
        fi

        set +e
        "$QEMU" -L "$SYSROOT" "$stem.exe" >"$stem.run.log" 2>&1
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
      gcc_r6 -std=gnu11 -O0 -fno-inline -fc99-inline-fallback -c \
        "$CASES/$case_name.c" -o "$stem.o" >"$stem.log" 2>&1
    else
      clang_r5 -std=gnu11 -O0 -fno-inline -fc99-inline-fallback -c \
        "$CASES/$case_name.c" -o "$stem.o" >"$stem.log" 2>&1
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

if rg -q ',fail,' "$OUT/assertions.csv" "$OUT/semantic-16.csv"; then
  exit 1
fi
