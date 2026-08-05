#!/usr/bin/env bash
# Phase 2 诊断三件套回归（本评测新增）：
#   -Wc99-inline-static 双侧告警（mutable static/thread_local）
#   -Werror=c99-inline-static 升级成 error
#   C++ 三选项静默 no-op
#   VM-sizeof 引用退出在 GCC 台账中记录为 address-taken
#   -fc99-inline-fallback × PCH 响亮报错（双侧）
# 输出：tests/results/phase2-additions/{cases,*.log,assertions.csv}
set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/tests/results/phase2-additions"
CASES="$OUT/cases"
GCC="$WS/tests/wrappers/gcc.sh"
CLANG="$WS/tests/wrappers/clang.sh"
mkdir -p "$CASES"
printf 'id,compiler,opt,status,diagnostic_evidence,symbol_evidence,detail\n' \
  >"$OUT/assertions.csv"

record() { printf '%s,%s,%s,%s,%s,%s,%s\n' "$@" >>"$OUT/assertions.csv"; }

# --- mutable static / thread_local warning ---
cat >"$CASES/static_inline.c" <<'EOF'
static int s;
inline int f(void) { return s++; }
int g(void) { return f(); }
EOF

cat >"$CASES/tls_inline.c" <<'EOF'
static _Thread_local int t;
inline int f(void) { return t; }
int g(void) { return f(); }
EOF

cat >"$CASES/const_static_inline.c" <<'EOF'
static const int c = 1;
inline int f(void) { return c; }
int g(void) { return f(); }
EOF

run_static_warn() {
  local compiler=$1 cc=$2 kind=$3
  local case_src="$CASES/${kind}_inline.c"
  local stem="$OUT/$compiler.$kind"
  "$cc" -std=gnu11 -O0 -fno-inline -Wc99-inline-static \
    -c "$case_src" -o "$stem.o" >"$stem.log" 2>&1 || true
  local diag=fail
  if [ "$kind" = const_static ]; then
    # 期望：无诊断
    if ! grep -qE "references (static|thread_local) object" "$stem.log"; then
      diag=pass
    fi
  else
    grep -qE "references (static|thread_local) object" "$stem.log" && diag=pass
  fi
  local status=fail
  [ "$diag" = pass ] && status=pass
  record "${kind}_warn" "$compiler" O0 "$status" "$diag" na "mutable_static_diagnostic"
}

run_static_error() {
  local compiler=$1 cc=$2
  local stem="$OUT/$compiler.static_error"
  local rc=0
  "$cc" -std=gnu11 -O0 -fno-inline -Werror=c99-inline-static \
    -c "$CASES/static_inline.c" -o "$stem.o" >"$stem.log" 2>&1 || rc=$?
  local diag=fail
  grep -qE "error: .*references static object" "$stem.log" && diag=pass
  local status=fail
  [ "$diag" = pass ] && [ "$rc" -ne 0 ] && status=pass
  record "static_error" "$compiler" O0 "$status" "$diag" "exit=$rc" "werror_upgrade"
}

# --- C++ no-op ---
cat >"$CASES/static_inline_cpp.cpp" <<'EOF'
static int s;
inline int f(void) { return s++; }
int g(void) { return f(); }
EOF

run_cpp_noop() {
  local compiler=$1 cc=$2
  local stem="$OUT/$compiler.cpp_noop"
  "$cc" -std=c++17 -O0 -fno-inline -Wc99-inline-static -Wc99-inline-fallback \
    -fc99-inline-fallback -c "$CASES/static_inline_cpp.cpp" -o "$stem.o" \
    >"$stem.log" 2>&1 || true
  local diag=pass
  if grep -qE "c99-inline|C99 inline" "$stem.log"; then
    diag=fail
  fi
  local status=fail
  [ "$diag" = pass ] && status=pass
  record "cpp_noop" "$compiler" O0 "$status" "$diag" na "c99_options_silent_in_cpp"
}

# --- VM-sizeof address-taken ledger (GCC) ---
cat >"$CASES/vm_sizeof_addr.c" <<'EOF'
extern int n;
inline int f(void) { return 1; }
int g(void) { int a[(f, n)]; return sizeof(a); }
EOF

run_vm_sizeof() {
  local compiler=$1 cc=$2
  local stem="$OUT/$compiler.vm_sizeof"
  "$cc" -std=gnu11 -O0 -fno-inline -fc99-inline-fallback -Wc99-inline-fallback \
    -c "$CASES/vm_sizeof_addr.c" -o "$stem.o" >"$stem.log" 2>&1 || true
  local diag=fail
  grep -qE "excluded: address-taken" "$stem.log" && diag=pass
  local status=fail
  [ "$diag" = pass ] && status=pass
  record "vm_sizeof_address_taken" "$compiler" O0 "$status" "$diag" na \
    "vla_sizeof_reference_ledger"
}

# --- flag × PCH error ---
cat >"$CASES/pch_hdr.h" <<'EOF'
inline int f(void) { return 1; }
EOF

run_pch_error() {
  local compiler=$1 cc=$2
  local stem="$OUT/$compiler.pch_error"
  local rc=0
  if [ "$compiler" = clang ]; then
    "$cc" -x c-header -Xclang -emit-pch -fc99-inline-fallback \
      "$CASES/pch_hdr.h" -o "$stem.pch" >"$stem.log" 2>&1 || rc=$?
  else
    # GCC: create a real PCH output; -x c-header -o header.h.gch
    "$cc" -x c-header -fc99-inline-fallback \
      "$CASES/pch_hdr.h" -o "$stem.h.gch" >"$stem.log" 2>&1 || rc=$?
  fi
  local diag=fail
  grep -qE "precompiled headers cannot be used with -fc99-inline-fallback" \
    "$stem.log" && diag=pass
  local status=fail
  [ "$diag" = pass ] && [ "$rc" -ne 0 ] && status=pass
  record "pch_error" "$compiler" O0 "$status" "$diag" "exit=$rc" \
    "flag_pch_loud_error"
}

for pair in "gcc:$GCC" "clang:$CLANG"; do
  compiler=${pair%%:*}; cc=${pair#*:}
  run_static_warn "$compiler" "$cc" static
  run_static_warn "$compiler" "$cc" tls
  run_static_warn "$compiler" "$cc" const_static
  run_static_error "$compiler" "$cc"
  run_cpp_noop "$compiler" "$cc"
  run_vm_sizeof "$compiler" "$cc"
  run_pch_error "$compiler" "$cc"
done

if grep -qE ',fail,' "$OUT/assertions.csv"; then exit 1; fi
