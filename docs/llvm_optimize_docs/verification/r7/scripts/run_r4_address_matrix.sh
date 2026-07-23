#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/artifacts/r4-address-matrix"
CASES="$OUT/cases"
INSTALL="${INSTALL:-$ROOT/builds/gcc-r4-install}"
SYS="${SYS:-/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.armv7l.0}"
X86="${X86:-/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.x86_64.0}"
QEMU="${QEMU:-$X86/usr/bin/qemu-arm-static}"
CLANG="${CLANG:-/home/linhao/Toolchain/development/MLGO/llvm_optimize_docs/codex-verification-round3-results-20260710/builds/llvm-r3-build/bin/clang}"
LLVM_DIS="${LLVM_DIS:-$X86/usr/bin/llvm-dis}"
GCC="${GCC:-$INSTALL/usr/bin/armv7l-tizen-linux-gnueabi-gcc}"
GCC_NM="${GCC_NM:-$INSTALL/usr/bin/armv7l-tizen-linux-gnueabi-gcc-nm}"
LD_BFD="${LD_BFD:-$INSTALL/usr/bin/armv7l-tizen-linux-gnueabi-ld}"
LD_LLD="${LD_LLD:-$SYS/usr/bin/ld.lld}"

mkdir -p "$OUT" "$CASES"
export PATH="$INSTALL/usr/bin:$PATH"
export LD_LIBRARY_PATH="$INSTALL/usr/lib64:$INSTALL/usr/lib:${LD_LIBRARY_PATH:-}"

record() {
  printf '%s,%s,%s,%s,%s,%s,%s,%s\n' \
    "$1" "$2" "$3" "$4" "$5" "$6" "$7" "$8" >>"$OUT/assertions.csv"
}

compile_obj() {
  local compiler="$1" mode="$2" source="$3" object="$4" log="$5"
  local lto=()
  case "$mode" in
    gcc_lto) lto=(-flto) ;;
    clang_thinlto) lto=(-flto=thin) ;;
    clang_fulllto) lto=(-flto) ;;
  esac
  if [ "$compiler" = gcc ]; then
    "$GCC" -std=gnu11 -O0 -fno-inline -fPIC -fc99-inline-fallback \
      -fno-unwind-tables -fno-asynchronous-unwind-tables "${lto[@]}" \
      -c "$source" -o "$object" >"$log" 2>&1
  else
    "$CLANG" --target=armv7l-tizen-linux-gnueabi --sysroot="$SYS" \
      -std=gnu11 -O0 -fno-inline -fPIC -fc99-inline-fallback \
      -fno-unwind-tables -fno-asynchronous-unwind-tables "${lto[@]}" \
      -c "$source" -o "$object" >"$log" 2>&1
  fi
}

inspect_object() {
  local object="$1"
  file "$object" >"$object.file"
  readelf -s -W "$object" >"$object.sym" 2>&1 || true
  readelf -r -W "$object" >"$object.reloc" 2>&1 || true
  readelf -g -W "$object" >"$object.groups" 2>&1 || true
  strings "$object" >"$object.strings" 2>&1 || true
  "$GCC_NM" "$object" >"$object.nm" 2>&1 || true
  if rg -q 'LLVM IR bitcode' "$object.file"; then
    "$LLVM_DIS" "$object" -o "$object.ll" >"$object.dis.log" 2>&1 || true
  fi
}

object_has() {
  local object="$1" pattern="$2"
  rg -q "$pattern" "$object.sym" "$object.reloc" "$object.groups" \
    "$object.strings" "$object.ll" "$object.nm" 2>/dev/null
}

link_objects() {
  local mode="$1" output="$2" log="$3"
  shift 3
  case "$mode" in
    *_bfd)
      "$LD_BFD" -e _start "$@" -o "$output" >"$log" 2>&1
      ;;
    *_lld)
      "$QEMU" -L "$SYS" "$LD_LLD" -e _start "$@" -o "$output" \
        >"$log" 2>&1
      ;;
    gcc_lto)
      "$GCC" -nostdlib -O0 -fno-inline -flto -Wl,-e,_start "$@" \
        -o "$output" >"$log" 2>&1
      ;;
    clang_thinlto|clang_fulllto)
      "$QEMU" -L "$SYS" "$LD_LLD" -e _start "$@" -o "$output" \
        >"$log" 2>&1
      ;;
  esac
}

link_shared() {
  local mode="$1" output="$2" log="$3"
  shift 3
  case "$mode" in
    *_bfd) "$LD_BFD" -shared "$@" -o "$output" >"$log" 2>&1 ;;
    *_lld) "$QEMU" -L "$SYS" "$LD_LLD" -shared "$@" -o "$output" >"$log" 2>&1 ;;
    gcc_lto) "$GCC" -nostdlib -shared -flto "$@" -o "$output" >"$log" 2>&1 ;;
    clang_thinlto|clang_fulllto)
      "$QEMU" -L "$SYS" "$LD_LLD" -shared "$@" -o "$output" >"$log" 2>&1
      ;;
  esac
}

run_exit() {
  local exe="$1" stem="$2"
  if "$QEMU" -L "$SYS" "$exe" >"$stem.run.log" 2>&1; then
    printf '0\n' >"$stem.exit"
  else
    printf '%s\n' "$?" >"$stem.exit"
  fi
}

cat >"$CASES/a.r5.c" <<'EOF_A_R5'
inline int f(void) { return 11; }
int call_r5(void) { return f(); }
void *addr_r5(void) { return (void *)&f; }
EOF_A_R5
cat >"$CASES/a.r3.c" <<'EOF_A_R3'
extern inline int f(void) { return 22; }
int call_r3(void) { return f(); }
void *addr_r3(void) { return (void *)&f; }
EOF_A_R3
cat >"$CASES/a.start.c" <<'EOF_A_START'
extern int f(void);
extern int call_r5(void);
extern int call_r3(void);
extern void *addr_r5(void);
extern void *addr_r3(void);
void _start(void) {
  int code = 0;
  if (call_r5() == 22) code |= 1;
  if (addr_r5() == addr_r3()) code |= 2;
  if (addr_r5() == (void *)&f) code |= 4;
  if (call_r3() == 22) code |= 8;
  __asm__ volatile("mov r0, %0\n\tmov r7, #1\n\tsvc #0" :: "r"(code) : "r0", "r7", "memory");
  __builtin_unreachable();
}
EOF_A_START

cat >"$CASES/b.r5.c" <<'EOF_B_R5'
inline int f(void) { return 11; }
int call_r5(void) { return f(); }
EOF_B_R5
cat >"$CASES/b.r3.c" <<'EOF_B_R3'
extern inline int f(void) { return 22; }
int call_r3(void) { return f(); }
void *addr_r3(void) { return (void *)&f; }
EOF_B_R3
cat >"$CASES/b.start.c" <<'EOF_B_START'
extern int f(void);
extern int call_r5(void);
extern int call_r3(void);
extern void *addr_r3(void);
void _start(void) {
  int code = 0;
  if (call_r5() == 11) code |= 1;
  if (call_r3() == 22) code |= 2;
  if (addr_r3() == (void *)&f) code |= 4;
  __asm__ volatile("mov r0, %0\n\tmov r7, #1\n\tsvc #0" :: "r"(code) : "r0", "r7", "memory");
  __builtin_unreachable();
}
EOF_B_START

cat >"$CASES/c.call.c" <<'EOF_C_CALL'
inline int f(void) { return 33; }
int call_a(void) { return f(); }
EOF_C_CALL
cat >"$CASES/c.address.c" <<'EOF_C_ADDR'
inline int f(void) { return 33; }
void *volatile f_address = (void *)&f;
void *addr_b(void) { return f_address; }
EOF_C_ADDR
cat >"$CASES/c.start.c" <<'EOF_C_START'
extern int call_a(void);
extern void *addr_b(void);
void _start(void) {
  int code = call_a() + (addr_b() != 0);
  __asm__ volatile("mov r0, %0\n\tmov r7, #1\n\tsvc #0" :: "r"(code) : "r0", "r7", "memory");
  __builtin_unreachable();
}
EOF_C_START

cat >"$CASES/d.a.c" <<'EOF_D_A'
inline int f(void) { return 3; }
int call_a(void) { return f(); }
EOF_D_A
cat >"$CASES/d.b.c" <<'EOF_D_B'
inline int f(void) { return 3; }
int call_b(void) { return f(); }
EOF_D_B
cat >"$CASES/d.start.c" <<'EOF_D_START'
extern int call_a(void);
extern int call_b(void);
void _start(void) {
  int code = call_a() * 10 + call_b();
  __asm__ volatile("mov r0, %0\n\tmov r7, #1\n\tsvc #0" :: "r"(code) : "r0", "r7", "memory");
  __builtin_unreachable();
}
EOF_D_START

printf '%s\n' 'case,mode,compile,status,relocation,symbol,runtime,detail' \
  >"$OUT/assertions.csv"

read -r -a modes <<< "${MODES:-gcc_bfd gcc_lld clang_bfd clang_lld mixed_gcc_clang_bfd mixed_gcc_clang_lld mixed_clang_gcc_bfd mixed_clang_gcc_lld gcc_lto clang_thinlto clang_fulllto}"

for case_name in a b c d; do
  for mode in "${modes[@]}"; do
    stem="$OUT/${case_name}.${mode}"
    compiler1=gcc
    compiler2=gcc
    compiler_start=gcc
    case "$mode" in
      clang_bfd|clang_lld|clang_thinlto|clang_fulllto)
        compiler1=clang; compiler2=clang; compiler_start=clang ;;
      mixed_gcc_clang_*) compiler1=gcc; compiler2=clang; compiler_start=gcc ;;
      mixed_clang_gcc_*) compiler1=clang; compiler2=gcc; compiler_start=gcc ;;
    esac

    case "$case_name" in
      a) source1="$CASES/a.r5.c"; source2="$CASES/a.r3.c"; source_start="$CASES/a.start.c"; expected_exit=15 ;;
      b) source1="$CASES/b.r5.c"; source2="$CASES/b.r3.c"; source_start="$CASES/b.start.c"; expected_exit=7 ;;
      c) source1="$CASES/c.call.c"; source2="$CASES/c.address.c"; source_start="$CASES/c.start.c"; expected_exit=link_fail ;;
      d) source1="$CASES/d.a.c"; source2="$CASES/d.b.c"; source_start="$CASES/d.start.c"; expected_exit=33 ;;
    esac

    compile_status=pass
    if ! compile_obj "$compiler1" "$mode" "$source1" "$stem.1.o" "$stem.1.compile.log" ||
       ! compile_obj "$compiler2" "$mode" "$source2" "$stem.2.o" "$stem.2.compile.log" ||
       ! compile_obj "$compiler_start" "$mode" "$source_start" "$stem.start.o" "$stem.start.compile.log"; then
      compile_status=fail
    fi

    if [ "$compile_status" = fail ]; then
      record "$case_name" "$mode" "$compiler1+$compiler2" fail fail fail fail compile_failed
      continue
    fi

    inspect_object "$stem.1.o"
    inspect_object "$stem.2.o"
    inspect_object "$stem.start.o"
    relocation_status=pass
    case "$case_name" in
      a)
        if object_has "$stem.1.o" 'f\.c99if' || ! object_has "$stem.1.o" '(^|[^[:alnum:]_.])f($|[^[:alnum:]_.])'; then relocation_status=fail; fi
        ;;
      b)
        if ! object_has "$stem.1.o" 'f\.c99if'; then relocation_status=fail; fi
        ;;
      c)
        if ! object_has "$stem.1.o" 'f\.c99if' || object_has "$stem.2.o" 'f\.c99if' ||
           ! object_has "$stem.2.o" '(^|[^[:alnum:]_.])f($|[^[:alnum:]_.])'; then relocation_status=fail; fi
        ;;
      d)
        if ! object_has "$stem.1.o" 'f\.c99if' || ! object_has "$stem.2.o" 'f\.c99if'; then relocation_status=fail; fi
        ;;
    esac

    link_ok=yes
    if ! link_objects "$mode" "$stem.exe" "$stem.link.log" \
        "$stem.start.o" "$stem.1.o" "$stem.2.o"; then
      link_ok=no
    fi

    symbol_status=pass
    runtime_status=pass
    detail=ok
    if [ "$case_name" = c ]; then
      if [ "$link_ok" = yes ] || ! rg -qi 'undefined.*f|unresolved.*f' "$stem.link.log"; then
        symbol_status=fail
        runtime_status=fail
        detail=expected_loud_undefined_f_failure
      else
        detail=undefined_f_link_failure_as_expected
      fi
    elif [ "$link_ok" = no ]; then
      symbol_status=fail
      runtime_status=fail
      detail=unexpected_link_failure
    else
      readelf -s -W "$stem.exe" >"$stem.exe.sym"
      readelf --dyn-syms -W "$stem.exe" >"$stem.exe.dynsym"
      fallback_count="$(rg -c 'f\.c99if$' "$stem.exe.sym" || true)"
      fallback_count="${fallback_count:-0}"
      case "$case_name" in
        a) if [ "$fallback_count" -ne 0 ]; then symbol_status=fail; fi ;;
        b|d) if [ "$fallback_count" -ne 1 ]; then symbol_status=fail; fi ;;
      esac
      run_exit "$stem.exe" "$stem"
      if [ "$(cat "$stem.exit")" != "$expected_exit" ]; then
        runtime_status=fail
        detail=wrong_exit
      fi
    fi

    if [ "$case_name" = b ] && [ "$link_ok" = yes ]; then
      if link_shared "$mode" "$stem.so" "$stem.so.link.log" "$stem.1.o" "$stem.2.o"; then
        readelf --dyn-syms -W "$stem.so" >"$stem.so.dynsym"
        readelf -s -W "$stem.so" >"$stem.so.sym"
        if ! rg -q 'FUNC[[:space:]]+GLOBAL[[:space:]]+DEFAULT.* f$' "$stem.so.dynsym" ||
           rg -q 'f\.c99if' "$stem.so.dynsym"; then
          symbol_status=fail
          detail=w4_dynsym_regression
        fi
      else
        symbol_status=fail
        detail=shared_link_failed
      fi
    fi

    status=pass
    if [ "$compile_status" = fail ] || [ "$relocation_status" = fail ] ||
       [ "$symbol_status" = fail ] || [ "$runtime_status" = fail ]; then
      status=fail
    fi
    record "$case_name" "$mode" "$compiler1+$compiler2" "$status" \
      "$relocation_status" "$symbol_status" "$runtime_status" "$detail"
  done
done

if rg -q ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
