#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/artifacts/r5-linkage-lto"
CASES="$OUT/cases"
CLANG="${CLANG:-$ROOT/builds/llvm-r5-build-3/bin/clang}"
GCC="${GCC:-$ROOT/builds/gcc-r5-build-2/gcc/xgcc}"
GCC_BUILD="${GCC_BUILD:-$ROOT/builds/gcc-r5-build-2/gcc}"
SYSROOT="${SYSROOT:-/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.armv7l.0}"
HOSTROOT="${HOSTROOT:-/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.x86_64.0}"
QEMU="${QEMU:-$HOSTROOT/usr/bin/qemu-arm-static}"
LLD="${LLD:-$SYSROOT/usr/bin/ld.lld}"
TARGET="${TARGET:-armv7l-tizen-linux-gnueabi}"

mkdir -p "$CASES"

cat >"$CASES/tiny.c" <<'EOF'
inline int tiny(int x) { return x + 1; }
int call_tiny(int x) { return tiny(x); }
EOF

cat >"$CASES/a.c" <<'EOF'
inline int f(void) { return 11; }
int a(void) { return f(); }
EOF

cat >"$CASES/b.c" <<'EOF'
inline int f(void) { return 22; }
int b(void) { return f(); }
EOF

cat >"$CASES/start.S" <<'EOF'
.syntax unified
.text
.global _start
.type _start,%function
_start:
  bl a
  mov r4, r0
  bl b
  cmp r4, r0
  bne .Lfail
  cmp r0, #11
  beq .Lok
  cmp r0, #22
  beq .Lok
.Lfail:
  mov r0, #1
  b .Lexit
.Lok:
  mov r0, #0
.Lexit:
  mov r7, #1
  svc #0
.size _start, .-_start
EOF

printf '%s\n' \
  'assertion,mode,compiler,status,linkage,c99if_symbols,undefined_f,runtime_exit,detail' \
  >"$OUT/assertions.csv"

status=pass
detail=ok
"$CLANG" -std=gnu11 -O0 -fno-inline -fc99-inline-fallback \
  -S -emit-llvm "$CASES/tiny.c" -o "$OUT/tiny.O0.ll" \
  >"$OUT/tiny.O0.log" 2>&1
linkage="$(rg -o 'define linkonce_odr hidden[^@]*@tiny\.c99if' \
  "$OUT/tiny.O0.ll" || true)"
comdat_count="$(rg -c '^\$tiny\.c99if = comdat any$' "$OUT/tiny.O0.ll" || true)"
[ -n "$linkage" ] || { status=fail; detail=missing_linkonce_odr_hidden; }
[ "${comdat_count:-0}" -eq 1 ] || { status=fail; detail=missing_comdat; }
printf 'D1b_linkage,O0,clang,%s,%s,%s,0,na,%s\n' \
  "$status" "${linkage:-missing}" "${comdat_count:-0}" "$detail" \
  >>"$OUT/assertions.csv"

for opt in O2 Os; do
  for compiler in clang gcc; do
    stem="$OUT/tiny.$compiler.$opt"
    if [ "$compiler" = clang ]; then
      "$CLANG" -std=gnu11 "-$opt" -fc99-inline-fallback -S \
        "$CASES/tiny.c" -o "$stem.s" >"$stem.log" 2>&1
    else
      "$GCC" -B"$GCC_BUILD/" -std=gnu11 "-$opt" \
        -fc99-inline-fallback -S "$CASES/tiny.c" -o "$stem.s" \
        >"$stem.log" 2>&1
    fi
    count="$(rg -c '\.c99if' "$stem.s" || true)"
    row_status=pass
    row_detail=fully_inlined
    if [ "${count:-0}" -ne 0 ]; then
      row_status=fail
      row_detail=residual_fallback
    fi
    printf 'fully_inlined,%s,%s,%s,na,%s,0,na,%s\n' \
      "$opt" "$compiler" "$row_status" "${count:-0}" "$row_detail" \
      >>"$OUT/assertions.csv"
  done
done

"$CLANG" --target="$TARGET" -marm -c "$CASES/start.S" \
  -o "$OUT/start.o" >"$OUT/start.log" 2>&1

for mode in native thin full; do
  case "$mode" in
    native) lto_flags=() ;;
    thin) lto_flags=(-flto=thin) ;;
    full) lto_flags=(-flto) ;;
  esac

  mode_dir="$OUT/divergent-$mode"
  mkdir -p "$mode_dir"
  for unit in a b; do
    "$CLANG" --target="$TARGET" -marm -std=gnu11 -O0 -fno-inline \
      -fc99-inline-fallback "${lto_flags[@]}" -c "$CASES/$unit.c" \
      -o "$mode_dir/$unit.o" >"$mode_dir/$unit.log" 2>&1
  done

  "$QEMU" -L "$SYSROOT" "$LLD" -m armelf_linux_eabi -e _start \
    -o "$mode_dir/divergent" "$OUT/start.o" \
    "$mode_dir/a.o" "$mode_dir/b.o" >"$mode_dir/link.log" 2>&1

  set +e
  "$QEMU" -L "$SYSROOT" "$mode_dir/divergent" \
    >"$mode_dir/run.log" 2>&1
  runtime_exit=$?
  set -e

  readelf -Ws "$mode_dir/divergent" >"$mode_dir/symbols.txt"
  c99if_count="$(awk '$8 ~ /^f\.c99if$/ {n++} END {print n+0}' \
    "$mode_dir/symbols.txt")"
  undefined_f="$(awk '$7 == "UND" && $8 ~ /^f(\.c99if)?$/ {n++} END {print n+0}' \
    "$mode_dir/symbols.txt")"
  row_status=pass
  row_detail=selected_body_accepted
  [ "$runtime_exit" -eq 0 ] || { row_status=fail; row_detail=runtime_divergence; }
  [ "$undefined_f" -eq 0 ] || { row_status=fail; row_detail=undefined_f; }
  [ "$c99if_count" -ge 1 ] || { row_status=fail; row_detail=missing_selected_fallback; }
  printf 'divergent_body,%s,clang,%s,linkonce_odr,%s,%s,%s,%s\n' \
    "$mode" "$row_status" "$c99if_count" "$undefined_f" \
    "$runtime_exit" "$row_detail" >>"$OUT/assertions.csv"
done

if rg -q ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
