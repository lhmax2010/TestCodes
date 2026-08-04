#!/usr/bin/env bash
# Ported from docs/llvm_optimize_docs/verification/r7/scripts/run_r5_linkage_lto.sh
# 移植映射（详见 tests/README.md）：
#   ARM→x86_64 原生编译/执行；qemu-arm→原生执行；qemu 内运行 ARM ld.lld→原生 ld.lld
#   （-m armelf_linux_eabi 随之去除，仿真由输入对象推断为 elf_x86_64）；
#   ARM start.S heredoc → tests/fixtures/r5_lto_start_x86_64.S（语义逐条对齐）；
#   rg→grep -E。cases 仍由本脚本生成，落 $OUT/cases（对应原 artifacts 内布局）。
# 环境变量接口保留：CLANG/GCC/LLD 生效；GCC_BUILD 默认空，非空时透传 -B"$GCC_BUILD/"；
# SYSROOT/HOSTROOT/QEMU/TARGET 接收但原生移植不再使用。
# 断言格与判定逻辑逐格保留（8 格：D1b_linkage×1 + fully_inlined×4 + divergent_body×3）。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/r5-linkage-lto"
CASES="$OUT/cases"
CLANG="${CLANG:-$WS/tests/wrappers/clang.sh}"
GCC="${GCC:-$WS/tests/wrappers/gcc.sh}"
GCC_BUILD="${GCC_BUILD:-}"
LLD="${LLD:-$WS/build/llvm-r6/bin/ld.lld}"
SYSROOT="${SYSROOT:-}"
HOSTROOT="${HOSTROOT:-}"
QEMU="${QEMU:-}"
TARGET="${TARGET:-}"
: "$SYSROOT" "$HOSTROOT" "$QEMU" "$TARGET"  # 接口保留；原生移植不使用
START_FIXTURE="$WS/tests/fixtures/r5_lto_start_x86_64.S"

gcc_b=()
[ -n "$GCC_BUILD" ] && gcc_b=(-B"$GCC_BUILD/")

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

printf '%s\n' \
  'assertion,mode,compiler,status,linkage,c99if_symbols,undefined_f,runtime_exit,detail' \
  >"$OUT/assertions.csv"

status=pass
detail=ok
"$CLANG" -std=gnu11 -O0 -fno-inline -fc99-inline-fallback \
  -S -emit-llvm "$CASES/tiny.c" -o "$OUT/tiny.O0.ll" \
  >"$OUT/tiny.O0.log" 2>&1
linkage="$(grep -oE 'define linkonce_odr hidden[^@]*@tiny\.c99if' \
  "$OUT/tiny.O0.ll" || true)"
comdat_count="$(grep -cE '^\$tiny\.c99if = comdat any$' "$OUT/tiny.O0.ll" || true)"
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
      "$GCC" "${gcc_b[@]}" -std=gnu11 "-$opt" \
        -fc99-inline-fallback -S "$CASES/tiny.c" -o "$stem.s" \
        >"$stem.log" 2>&1
    fi
    count="$(grep -cE '\.c99if' "$stem.s" || true)"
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

"$CLANG" -c "$START_FIXTURE" -o "$OUT/start.o" >"$OUT/start.log" 2>&1

for mode in native thin full; do
  case "$mode" in
    native) lto_flags=() ;;
    thin) lto_flags=(-flto=thin) ;;
    full) lto_flags=(-flto) ;;
  esac

  mode_dir="$OUT/divergent-$mode"
  mkdir -p "$mode_dir"
  for unit in a b; do
    "$CLANG" -std=gnu11 -O0 -fno-inline \
      -fc99-inline-fallback "${lto_flags[@]}" -c "$CASES/$unit.c" \
      -o "$mode_dir/$unit.o" >"$mode_dir/$unit.log" 2>&1
  done

  "$LLD" -e _start \
    -o "$mode_dir/divergent" "$OUT/start.o" \
    "$mode_dir/a.o" "$mode_dir/b.o" >"$mode_dir/link.log" 2>&1

  set +e
  "$mode_dir/divergent" \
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

if grep -qE ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
