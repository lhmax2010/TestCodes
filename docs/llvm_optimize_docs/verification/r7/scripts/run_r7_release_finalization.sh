#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
R5="$(dirname "$ROOT")/codex-verification-r5-results-20260722"
OUT="$ROOT/artifacts/r7-release-finalization"
CASES="$OUT/cases"
CLANG="$ROOT/builds/llvm-r7-build/bin/clang"
TARGET=armv7l-tizen-linux-gnueabi
SYSROOT=/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.armv7l.0
TOOLROOT=/home/linhao/GBS-ROOT-TOOLCHAIN-GCC-R4-20260714/local/BUILD-ROOTS/scratch.x86_64.0
OBJDUMP="$TOOLROOT/usr/bin/$TARGET-objdump"
TOOL_LIB="$TOOLROOT/usr/lib64"

mkdir -p "$CASES"

dump_arm() {
  LD_LIBRARY_PATH="$TOOL_LIB${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    "$OBJDUMP" -dr "$1"
}

cat >"$CASES/self_recursive.c" <<'EOF'
inline int f(int n) { return n > 0 ? n + f(n - 1) : 0; }
int call(int n) { return f(n); }
EOF

cat >"$CASES/mutual_static.c" <<'EOF'
static int helper(int n);
inline int f(int n) { return n > 0 ? helper(n - 1) : 1; }
static int helper(int n) { return n > 0 ? f(n - 1) : 2; }
int call(int n) { return f(n); }
EOF

cat >"$CASES/late_candidate_user.c" <<'EOF'
inline int a(int n) { return n + 1; }
inline int b(int n) { return a(n) + 2; }
int call(int n) { return b(n); }
EOF

cat >"$CASES/late_address.c" <<'EOF'
inline int f(int n) { return n + 1; }
static int deferred_address_user(int n) {
  int (*fp)(int) = &f;
  return fp(n);
}
int call(int n) { return deferred_address_user(n); }
EOF

cat >"$CASES/annotate_candidate.c" <<'EOF'
inline __attribute__((annotate("r6-candidate"))) int f(int n) {
  return n + 1;
}
int call(int n) { return f(n); }
EOF

cat >"$CASES/coverage_candidate.c" <<'EOF'
inline int f(int n) { return n > 0 ? n + 1 : 1; }
int call(int n) { return f(n); }
EOF

count_re() {
  local pattern="$1" file="$2"
  (rg --pcre2 -c "$pattern" "$file" || true) | \
    awk '{n += $1} END {print n + 0}'
}

printf '%s\n' \
  'case,opt,status,c99if_ir_defs,c99if_obj_defs,original_ir_refs,ir_target,symbol_evidence,disasm_evidence,metadata_evidence,diagnostic_evidence,detail' \
  >"$OUT/assertions.csv"

for case_name in self_recursive mutual_static late_candidate_user \
    late_address annotate_candidate coverage_candidate; do
  for opt in O0 O2; do
    stem="$OUT/$case_name.$opt"
    extra=()
    if [ "$case_name" = coverage_candidate ]; then
      extra=(-fprofile-instr-generate -fcoverage-mapping)
    fi

    "$CLANG" -std=gnu11 "-$opt" -fno-inline -fc99-inline-fallback \
      -Wc99-inline-fallback "${extra[@]}" -S -emit-llvm \
      "$CASES/$case_name.c" -o "$stem.ll" >"$stem.ir.log" 2>&1
    "$CLANG" --target="$TARGET" --sysroot="$SYSROOT" -marm \
      -std=gnu11 "-$opt" -fno-inline -fc99-inline-fallback \
      "${extra[@]}" -c "$CASES/$case_name.c" -o "$stem.o" \
      >"$stem.obj.log" 2>&1

    readelf -sW "$stem.o" >"$stem.symbols.txt"
    dump_arm "$stem.o" >"$stem.disasm.txt"

    c99if_ir_defs="$(count_re '^define .*@[[:alnum:]_]+\.c99if\(' "$stem.ll")"
    c99if_obj_defs="$(awk '$4 == "FUNC" && $7 != "UND" && $8 ~ /\.c99if$/ {n++} END {print n+0}' "$stem.symbols.txt")"
    original_ir_refs="$(count_re '@(f|a|b)(?!\.c99if)(?=[(, )])' "$stem.ll")"
    ir_target=pass
    symbol_evidence=pass
    disasm_evidence=pass
    metadata_evidence=pass
    diagnostic_evidence=pass
    detail=ok

    if [ "$case_name" = late_address ]; then
      [ "$c99if_ir_defs" -eq 0 ] && [ "$c99if_obj_defs" -eq 0 ] || symbol_evidence=fail
      [ "$original_ir_refs" -ge 1 ] || ir_target=fail
      rg -q 'R_ARM_(CALL|JUMP24|GOT_PREL)[[:space:]]+f$' "$stem.disasm.txt" || disasm_evidence=fail
      rg -q 'excluded: address-taken' "$stem.ir.log" || diagnostic_evidence=fail
    else
      expected_defs=1
      [ "$case_name" = late_candidate_user ] && expected_defs=2
      [ "$c99if_ir_defs" -eq "$expected_defs" ] && \
        [ "$c99if_obj_defs" -eq "$expected_defs" ] || symbol_evidence=fail
      [ "$original_ir_refs" -eq 0 ] || ir_target=fail
      rg -q '\.c99if' "$stem.disasm.txt" || disasm_evidence=fail
      [ "$(count_re 'emitted a renamed fallback external definition' "$stem.ir.log")" -eq "$expected_defs" ] || diagnostic_evidence=fail
    fi

    case "$case_name" in
      self_recursive|mutual_static)
        rg -q 'call .*@f\.c99if\(' "$stem.ll" || ir_target=fail
        ;;
      late_candidate_user)
        rg -q 'call .*@a\.c99if\(' "$stem.ll" || ir_target=fail
        rg -q 'call .*@b\.c99if\(' "$stem.ll" || ir_target=fail
        ;;
      annotate_candidate)
        rg -q '@llvm\.global\.annotations.*@f\.c99if' "$stem.ll" || metadata_evidence=fail
        ;;
      coverage_candidate)
        rg -q 'covrec|__profc_' "$stem.ll" || metadata_evidence=fail
        rg -q 'f\.c99if' "$stem.ll" || metadata_evidence=fail
        ;;
    esac

    status=pass
    for evidence in "$ir_target" "$symbol_evidence" "$disasm_evidence" \
        "$metadata_evidence" "$diagnostic_evidence"; do
      if [ "$evidence" = fail ]; then
        status=fail
        detail=release_finalization_mismatch
      fi
    done

    printf '%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' \
      "$case_name" "$opt" "$status" "$c99if_ir_defs" "$c99if_obj_defs" \
      "$original_ir_refs" "$ir_target" "$symbol_evidence" \
      "$disasm_evidence" "$metadata_evidence" "$diagnostic_evidence" \
      "$detail" >>"$OUT/assertions.csv"
  done
done

if rg -q ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
