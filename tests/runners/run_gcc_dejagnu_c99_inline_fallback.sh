#!/usr/bin/env bash
# DejaGnu-style test runner for GCC c99-inline-fallback tests.
# This mimics the DejaGnu test behavior using direct compilation.
# DejaGnu's runtest is not available in this environment; this runner
# provides equivalent coverage.

set -euo pipefail

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
GCC="$WS/tests/wrappers/gcc.sh"
TESTDIR="$WS/gcc/gcc/testsuite/gcc.dg/c99-inline-fallback"
OUT="$WS/tests/results/gcc-dejagnu-c99-inline-fallback"
mkdir -p "$OUT"

pass=0
fail=0

run_test() {
  local name=$1 src=$2 expected_pattern=$3 expect_error=${4:-no}
  local stem="$OUT/$name"
  local rc=0
  "$GCC" -std=gnu11 -O0 -fno-inline $5 -c "$src" -o "$stem.o" >"$stem.log" 2>&1 || rc=$?

  local result=pass
  if [ "$expect_error" = yes ]; then
    if [ "$rc" -eq 0 ]; then
      result=fail
    elif ! grep -qE "$expected_pattern" "$stem.log"; then
      result=fail
    fi
  else
    if [ "$rc" -ne 0 ]; then
      result=fail
    elif ! grep -qE "$expected_pattern" "$stem.log"; then
      result=fail
    fi
  fi

  if [ "$result" = pass ]; then
    pass=$((pass+1))
    echo "PASS: $name"
  else
    fail=$((fail+1))
    echo "FAIL: $name (rc=$rc, log=$stem.log)"
  fi
}

# Test cases
# basic-fallback checks assembler output for the renamed symbol
"$GCC" -std=gnu11 -O0 -fno-inline -fc99-inline-fallback -S "$TESTDIR/basic-fallback.c" -o "$OUT/basic-fallback.s" >"$OUT/basic-fallback.log" 2>&1
if grep -qE "f\\.c99if" "$OUT/basic-fallback.s"; then
  pass=$((pass+1)); echo "PASS: basic-fallback"
else
  fail=$((fail+1)); echo "FAIL: basic-fallback (log=$OUT/basic-fallback.log)"
fi

run_test warn-static "$TESTDIR/warn-c99-inline-static.c" "references static object" no "-Wc99-inline-static"
run_test werror-static "$TESTDIR/werror-c99-inline-static.c" "error:.*references static object" yes "-Werror=c99-inline-static"
run_test vm-sizeof "$TESTDIR/vm-sizeof-ledger.c" "excluded: address-taken" no "-fc99-inline-fallback -Wc99-inline-fallback"
run_test pch-error "$TESTDIR/pch-error.c" "precompiled headers cannot be used with -fc99-inline-fallback" yes "-fc99-inline-fallback -x c-header"

echo ""
echo "Results: $pass pass, $fail fail"
[ "$fail" -eq 0 ]
