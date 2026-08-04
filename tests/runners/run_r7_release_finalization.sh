#!/usr/bin/env bash
# Ported from docs/llvm_optimize_docs/verification/r7/scripts/run_r7_release_finalization.sh
# 移植映射（详见 tests/README.md）：
#   对象编译 --target=armv7l-tizen...--sysroot=...-marm → 宿主原生 x86_64；
#   交叉 objdump(TOOLROOT) → 宿主 objdump（dump_arm 名称保留自原 runner）；
#   rg --pcre2 → grep -E，两处语义等价改写：
#     (a) 原 late_address 反汇编断言 'R_ARM_(CALL|JUMP24|GOT_PREL)[[:space:]]+f$'
#         → x86_64 重定位类 'R_X86_64_(PLT32|REX_GOTPCRELX|GOTPCRELX|GOTPCREL|32|32S)'，
#         符号行尾容忍 objdump -dr 的 f-0x4 型 addend 尾缀（`f` 后仅允许 addend，
#         故仍不会误匹配 f.c99if）；
#     (b) 原 PCRE2 lookahead '@(f|a|b)(?!\.c99if)(?=[(, )])' → ERE '@(f|a|b)[(, )]'：
#         lookahead 通过条件 ≡ 下一字符 ∈ {( , , 空格 ) }（此时必非 `.c99if`），
#         逐位置等价，行计数（rg -c 语义）不变。
#   原脚本未使用的 R5=... 变量与 LD_LIBRARY_PATH 机制随交叉工具链一并去除。
# 环境变量接口：原 runner CLANG 为硬编码；移植版开放 CLANG 覆盖（默认
# tests/wrappers/clang.sh），行为与原硬编码唯一编译器等价。
# 断言格与判定逻辑逐格保留（12 格：6 case × O0/O2）。
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/r7-release-finalization"
CASES="$OUT/cases"
CLANG="${CLANG:-$WS/tests/wrappers/clang.sh}"
OBJDUMP=objdump

mkdir -p "$CASES"

dump_arm() {  # 名称保留自原 runner（宿主 objdump）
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
  (grep -cE "$pattern" "$file" || true) | \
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
    "$CLANG" -std=gnu11 "-$opt" -fno-inline -fc99-inline-fallback \
      "${extra[@]}" -c "$CASES/$case_name.c" -o "$stem.o" \
      >"$stem.obj.log" 2>&1

    readelf -sW "$stem.o" >"$stem.symbols.txt"
    dump_arm "$stem.o" >"$stem.disasm.txt"

    c99if_ir_defs="$(count_re '^define .*@[[:alnum:]_]+\.c99if\(' "$stem.ll")"
    c99if_obj_defs="$(awk '$4 == "FUNC" && $7 != "UND" && $8 ~ /\.c99if$/ {n++} END {print n+0}' "$stem.symbols.txt")"
    original_ir_refs="$(count_re '@(f|a|b)[(, )]' "$stem.ll")"
    ir_target=pass
    symbol_evidence=pass
    disasm_evidence=pass
    metadata_evidence=pass
    diagnostic_evidence=pass
    detail=ok

    if [ "$case_name" = late_address ]; then
      [ "$c99if_ir_defs" -eq 0 ] && [ "$c99if_obj_defs" -eq 0 ] || symbol_evidence=fail
      [ "$original_ir_refs" -ge 1 ] || ir_target=fail
      grep -qE 'R_X86_64_(PLT32|REX_GOTPCRELX|GOTPCRELX|GOTPCREL|32|32S)[[:space:]]+f([-+]0x[0-9a-f]+)?$' \
        "$stem.disasm.txt" || disasm_evidence=fail
      grep -qE 'excluded: address-taken' "$stem.ir.log" || diagnostic_evidence=fail
    else
      expected_defs=1
      [ "$case_name" = late_candidate_user ] && expected_defs=2
      [ "$c99if_ir_defs" -eq "$expected_defs" ] && \
        [ "$c99if_obj_defs" -eq "$expected_defs" ] || symbol_evidence=fail
      [ "$original_ir_refs" -eq 0 ] || ir_target=fail
      grep -qE '\.c99if' "$stem.disasm.txt" || disasm_evidence=fail
      [ "$(count_re 'emitted a renamed fallback external definition' "$stem.ir.log")" -eq "$expected_defs" ] || diagnostic_evidence=fail
    fi

    case "$case_name" in
      self_recursive|mutual_static)
        grep -qE 'call .*@f\.c99if\(' "$stem.ll" || ir_target=fail
        ;;
      late_candidate_user)
        grep -qE 'call .*@a\.c99if\(' "$stem.ll" || ir_target=fail
        grep -qE 'call .*@b\.c99if\(' "$stem.ll" || ir_target=fail
        ;;
      annotate_candidate)
        grep -qE '@llvm\.global\.annotations.*@f\.c99if' "$stem.ll" || metadata_evidence=fail
        ;;
      coverage_candidate)
        grep -qE 'covrec|__profc_' "$stem.ll" || metadata_evidence=fail
        grep -qE 'f\.c99if' "$stem.ll" || metadata_evidence=fail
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

if grep -qE ',fail,' "$OUT/assertions.csv"; then
  exit 1
fi
