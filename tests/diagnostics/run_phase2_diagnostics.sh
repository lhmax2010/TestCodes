#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT="${1:-$ROOT/docs/test_logs/phase_2_diagnostics}"
CLANG="${CLANG:-$ROOT/llvm-build/bin/clang}"
WORK="$OUT/work"
RESULTS="$OUT/results.csv"
COMMANDS="$OUT/commands.log"
SUMMARY="$OUT/summary.txt"
TRACE="$OUT/assertion_trace.log"

mkdir -p "$WORK"
: > "$COMMANDS"
: > "$TRACE"
printf 'status,name,detail\n' > "$RESULTS"

exec 19>"$TRACE"
export BASH_XTRACEFD=19
set -x

total=0
passed=0
failed=0
last_stdout=
last_stderr=
last_rc=0

record_result() {
  local status=$1
  local name=$2
  local detail=$3
  total=$((total + 1))
  if [[ "$status" == PASS ]]; then
    passed=$((passed + 1))
  else
    failed=$((failed + 1))
  fi
  detail=${detail//,/;}
  printf '%s,%s,%s\n' "$status" "$name" "$detail" >> "$RESULTS"
}

run_command() {
  local name=$1
  local expected_rc=$2
  shift 2
  last_stdout="$WORK/$name.stdout"
  last_stderr="$WORK/$name.stderr"
  printf '%q ' "$@" >> "$COMMANDS"
  printf '> %q 2> %q\n' "$last_stdout" "$last_stderr" >> "$COMMANDS"
  set +e
  "$@" >"$last_stdout" 2>"$last_stderr"
  last_rc=$?
  set -e
  if [[ "$last_rc" -eq "$expected_rc" ]]; then
    record_result PASS "$name.rc" "rc=$last_rc"
  else
    record_result FAIL "$name.rc" "expected=$expected_rc actual=$last_rc"
  fi
}

assert_count() {
  local name=$1
  local expected=$2
  local pattern=$3
  local file=$4
  local actual
  actual=$(rg -c -- "$pattern" "$file" || true)
  actual=${actual:-0}
  if [[ "$actual" -eq "$expected" ]]; then
    record_result PASS "$name" "count=$actual pattern=$pattern"
  else
    record_result FAIL "$name" \
      "expected=$expected actual=$actual pattern=$pattern file=$file"
  fi
}

assert_exists() {
  local name=$1
  local path=$2
  if [[ -e "$path" ]]; then
    record_result PASS "$name" "exists=$path"
  else
    record_result FAIL "$name" "missing=$path"
  fi
}

assert_absent() {
  local name=$1
  local path=$2
  if [[ ! -e "$path" ]]; then
    record_result PASS "$name" "absent=$path"
  else
    record_result FAIL "$name" "unexpected=$path"
  fi
}

assert_files_equal() {
  local name=$1
  local left=$2
  local right=$3
  if cmp -s "$left" "$right"; then
    record_result PASS "$name" "byte-identical=$left:$right"
  else
    record_result FAIL "$name" "byte-different=$left:$right"
  fi
}

printf '%s\n' \
  'inline int f(void) { static int state; return ++state; }' \
  'int caller(void) { return f(); }' > "$WORK/mutable-local.c"

printf '%s\n' \
  'inline int f(void) {' \
  '  static _Thread_local int state;' \
  '  return ++state;' \
  '}' \
  'int caller(void) { return f(); }' > "$WORK/thread-local.c"

printf '%s\n' \
  'inline int f(void) { static const int state = 7; return state; }' \
  'int caller(void) { return f(); }' > "$WORK/const-local.c"

printf '%s\n' \
  'static int state;' \
  'inline int f(void) { return ++state; }' \
  'int caller(void) { return f(); }' > "$WORK/mutable-internal.c"

printf '%s\n' \
  'static const int state = 7;' \
  'inline int f(void) { return state; }' \
  'int caller(void) { return f(); }' > "$WORK/const-internal.c"

printf '%s\n' \
  'static int helper(void) { return 7; }' \
  'inline int f(void) { return helper(); }' \
  'int caller(void) { return f(); }' > "$WORK/function-internal.c"

printf '%s\n' \
  'inline int f(void) { return "state"[0]; }' \
  'int caller(void) { return f(); }' > "$WORK/string-literal.c"

printf '%s\n' \
  'extern int state;' \
  'inline int f(void) { return state; }' \
  'int caller(void) { return f(); }' > "$WORK/external-state.c"

printf '%s\n' \
  'static int mutable_state;' \
  'static const int immutable_state = 7;' \
  'inline int f(void) {' \
  '  static int local_state;' \
  '  return ++local_state + ++mutable_state + immutable_state;' \
  '}' \
  'int caller(void) { return f(); }' > "$WORK/both-state.c"

printf '%s\n' \
  'inline int f(void) { static int state; return ++state; }' \
  'extern int f(void);' \
  'int caller(void) { return f(); }' > "$WORK/late-extern.c"

printf '%s\n' \
  'extern int f(void);' \
  'inline int f(void) { static int state; return ++state; }' \
  'int caller(void) { return f(); }' > "$WORK/early-extern.c"

printf '%s\n' \
  'inline __attribute__((weak)) int f(void) {' \
  '  static int state;' \
  '  return ++state;' \
  '}' \
  'int caller(void) { return f(); }' > "$WORK/r8-weak.c"

printf '%s\n' \
  'inline int f(void) { static int state; return ++state; }' \
  'int (*address)(void) = f;' \
  'int caller(void) { return f(); }' > "$WORK/r9-address.c"

printf '%s\n' \
  'inline __attribute__((used)) int f(void) {' \
  '  static int state;' \
  '  return ++state;' \
  '}' \
  'int (*address)(void) = f;' > "$WORK/r8-r9.c"

printf '%s\n' \
  'inline int f(void) { static int state; return ++state; }' \
  > "$WORK/unreferenced.c"

printf '%s\n' \
  'static inline int f(void) { static int state; return ++state; }' \
  'int caller(void) { return f(); }' > "$WORK/static-inline.c"

printf '%s\n' \
  'extern inline int f(void) { static int state; return ++state; }' \
  'int caller(void) { return f(); }' > "$WORK/extern-inline.c"

printf '%s\n' \
  'inline __attribute__((__gnu_inline__)) int f(void) {' \
  '  static int state;' \
  '  return ++state;' \
  '}' \
  'int caller(void) { return f(); }' > "$WORK/gnu-attr.c"

printf '%s\n' \
  'inline int f(void) { static int state; return ++state; }' \
  'int caller(void) { return f(); }' > "$WORK/cxx.cpp"

printf '%s\n' \
  'extern int state;' \
  'inline int f(void) { extern int state; return state; }' \
  'int caller(void) { return f(); }' > "$WORK/block-extern.c"

printf '%s\n' \
  'extern _Thread_local int state;' \
  'inline int f(void) { extern _Thread_local int state; return state; }' \
  'int caller(void) { return f(); }' > "$WORK/block-extern-thread.c"

printf '%s\n' \
  'static int state;' \
  'inline int f(void) { extern int state; return ++state; }' \
  'int caller(void) { return f(); }' > "$WORK/block-redecl-internal.c"

printf '%s\n' \
  'typedef const int const_int;' \
  'inline int f(void) {' \
  '  static const int values[] = {1, 2, 3};' \
  '  static const_int scalar = 4;' \
  '  return values[0] + scalar;' \
  '}' \
  'int caller(void) { return f(); }' > "$WORK/local-immutable-forms.c"

printf '%s\n' \
  'static const int first_state = 1;' \
  'static const int second_state = 2;' \
  'inline int first(void) { return first_state; }' \
  'inline int second(void) { return second_state; }' \
  'int caller(void) { return first() + second(); }' > "$WORK/multiple-functions.c"

printf '%s\n' \
  'typedef const int const_int;' \
  'static const int values[] = {1, 2, 3};' \
  'static const_int scalar = 4;' \
  'inline int first(void) { return values[0]; }' \
  'inline int second(void) { return scalar; }' \
  'int caller(void) { return first() + second(); }' \
  > "$WORK/internal-immutable-forms.c"

printf '%s\n' \
  '#define DEFINE_MACRO_FUNCTION \' \
  '  inline int macro_function(void) { static int state; return ++state; }' \
  > "$WORK/macro-defs.h"

printf '%s\n' \
  '#include "macro-defs.h"' \
  'DEFINE_MACRO_FUNCTION' > "$WORK/macro-header.h"

printf '%s\n' \
  '#include "macro-header.h"' \
  'int caller(void) { return macro_function(); }' \
  > "$WORK/macro-header-use.c"

printf '%s\n' \
  '#pragma clang diagnostic push' \
  '#pragma clang diagnostic ignored "-Wc99-inline-static"' \
  'inline int ignored_function(void) { static int s; return ++s; }' \
  '#pragma clang diagnostic pop' \
  'inline int warned_function(void) { static int s; return ++s; }' \
  'int caller(void) { return ignored_function() + warned_function(); }' \
  > "$WORK/pragma-push-pop.c"

printf '%s\n' \
  'inline __attribute__((gnu_inline)) int f(void);' \
  'inline int f(void) { static int state; return ++state; }' \
  'int caller(void) { return f(); }' > "$WORK/gnu-attr-early.c"

printf '%s\n' \
  'inline int f(void);' \
  'inline __attribute__((gnu_inline)) int f(void) {' \
  '  static int state; return ++state;' \
  '}' \
  'int caller(void) { return f(); }' > "$WORK/gnu-attr-definition.c"

printf '%s\n' \
  'inline int f(void) { static int state; return ++state; }' \
  'inline __attribute__((gnu_inline)) int f(void);' \
  'int caller(void) { return f(); }' > "$WORK/gnu-attr-late.c"

printf '%s\n' \
  'inline int f(void) { static int state; return ++state; }' > "$WORK/pch.h"

printf '%s\n' \
  'int caller(void) { return f(); }' > "$WORK/pch-use.c"

printf '%s\n' \
  '#include "pch.h"' > "$WORK/pch-chain.h"

printf '%s\n' \
  'inline int f(void) { static int state; return ++state; }' > "$WORK/pch-cxx.hpp"

printf '%s\n' \
  'int caller() { return f(); }' > "$WORK/pch-use.cpp"

printf '%s\n' \
  '#pragma clang diagnostic ignored "-Wc99-inline-static"' \
  'inline int f(void) { static int state; return ++state; }' \
  'int caller(void) { return f(); }' > "$WORK/pragma-ignore.c"

printf '%s\n' \
  '#pragma clang diagnostic error "-Wc99-inline-static"' \
  'inline int f(void) { static int state; return ++state; }' \
  'int caller(void) { return f(); }' > "$WORK/pragma-error.c"

printf '%s\n' \
  '#pragma clang diagnostic error "-Wc99-inline-static"' \
  'static const int state = 7;' \
  'inline int f(void) { return state; }' \
  'int caller(void) { return f(); }' > "$WORK/pragma-error-immutable.c"

printf '%s\n' \
  'static const int state = 7;' \
  'inline int f(void) { return state; }' \
  '#pragma clang diagnostic ignored "-Wunused-variable"' \
  'int caller(void) { return f(); }' > "$WORK/immutable-after-pragma.c"

printf '%s\n' \
  'static const int state = 7;' \
  'inline int header_function(void) { return state; }' \
  > "$WORK/immutable-header.h"

printf '%s\n' \
  '#include "immutable-header.h"' \
  '#pragma clang diagnostic push' \
  '#pragma clang diagnostic ignored "-Wunused-variable"' \
  '#pragma clang diagnostic pop' \
  'int caller(void) { return header_function(); }' \
  > "$WORK/immutable-header-use.c"

printf '%s\n' \
  'static const int first_state = 1;' \
  'static const int second_state = 2;' \
  'inline int first(void) { return first_state; }' \
  '#pragma clang diagnostic ignored "-Wunused-variable"' \
  'inline int second(void) { return second_state; }' \
  '#pragma clang diagnostic warning "-Wunused-variable"' \
  'int caller(void) { return first() + second(); }' \
  > "$WORK/immutable-between-pragmas.c"

common=(-std=c11 -Wno-static-local-in-inline -fsyntax-only)

run_command default-off 0 "$CLANG" "${common[@]}" "$WORK/mutable-local.c"
assert_count default-off.diag 0 '\[-Wc99-inline-static\]' "$last_stderr"

run_command mutable-local 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/mutable-local.c"
assert_count mutable-local.diag 1 'mutable static or internal state' "$last_stderr"

run_command thread-local 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/thread-local.c"
assert_count thread-local.diag 1 'mutable static or internal state' "$last_stderr"

run_command const-local 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/const-local.c"
assert_count const-local.diag 0 '\[-Wc99-inline-static\]' "$last_stderr"

run_command mutable-internal 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/mutable-internal.c"
assert_count mutable-internal.diag 1 'mutable static or internal state' \
  "$last_stderr"

run_command const-internal 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/const-internal.c"
assert_count const-internal.diag 1 'transitive state-binding risk' "$last_stderr"

run_command function-internal 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/function-internal.c"
assert_count function-internal.diag 1 'transitive state-binding risk' \
  "$last_stderr"

run_command string-literal 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/string-literal.c"
assert_count string-literal.diag 1 'transitive state-binding risk' "$last_stderr"

run_command external-state 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/external-state.c"
assert_count external-state.diag 0 '\[-Wc99-inline-static\]' "$last_stderr"

run_command both-state 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/both-state.c"
assert_count both-state.diag 2 '\[-Wc99-inline-static\]' "$last_stderr"

run_command late-extern 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/late-extern.c"
assert_count late-extern.diag 0 '\[-Wc99-inline-static\]' "$last_stderr"

run_command early-extern 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/early-extern.c"
assert_count early-extern.diag 0 '\[-Wc99-inline-static\]' "$last_stderr"

run_command r8-weak 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/r8-weak.c"
assert_count r8-weak.diag 1 '\[-Wc99-inline-static\]' "$last_stderr"

run_command r9-address 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/r9-address.c"
assert_count r9-address.diag 1 '\[-Wc99-inline-static\]' "$last_stderr"

run_command r8-r9 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/r8-r9.c"
assert_count r8-r9.diag 1 '\[-Wc99-inline-static\]' "$last_stderr"

run_command unreferenced 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/unreferenced.c"
assert_count unreferenced.diag 1 '\[-Wc99-inline-static\]' "$last_stderr"

run_command static-inline 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/static-inline.c"
assert_count static-inline.diag 0 '\[-Wc99-inline-static\]' "$last_stderr"

run_command extern-inline 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/extern-inline.c"
assert_count extern-inline.diag 0 '\[-Wc99-inline-static\]' "$last_stderr"

run_command gnu89 0 "$CLANG" -std=gnu89 -Wno-static-local-in-inline \
  -Wc99-inline-static -fsyntax-only "$WORK/mutable-local.c"
assert_count gnu89.diag 0 '\[-Wc99-inline-static\]' "$last_stderr"

run_command gnu-attr 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/gnu-attr.c"
assert_count gnu-attr.diag 0 '\[-Wc99-inline-static\]' "$last_stderr"

run_command cxx 0 "$CLANG" -std=c++17 -Werror -Wc99-inline-static \
  -fsyntax-only "$WORK/cxx.cpp"
assert_count cxx.diag 0 'c99-inline-static|unknown-warning-option' "$last_stderr"

run_command cxx-all-options 0 "$CLANG" -std=c++17 -Werror \
  -fc99-inline-fallback -Wc99-inline-fallback -Wc99-inline-static \
  -fsyntax-only "$WORK/cxx.cpp"
assert_count cxx-all-options.diag 0 \
  'c99-inline|unknown-warning-option|argument unused' "$last_stderr"

run_command block-extern 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/block-extern.c"
assert_count block-extern.diag 0 '\[-Wc99-inline-static\]' "$last_stderr"

run_command block-extern-thread 0 "$CLANG" "${common[@]}" \
  -Wc99-inline-static "$WORK/block-extern-thread.c"
assert_count block-extern-thread.diag 0 '\[-Wc99-inline-static\]' "$last_stderr"

run_command block-redecl-internal 0 "$CLANG" "${common[@]}" \
  -Wc99-inline-static "$WORK/block-redecl-internal.c"
assert_count block-redecl-internal.diag 1 \
  'mutable static or internal state' "$last_stderr"

run_command local-immutable-forms 0 "$CLANG" "${common[@]}" \
  -Wc99-inline-static "$WORK/local-immutable-forms.c"
assert_count local-immutable-forms.diag 0 \
  '\[-Wc99-inline-static\]' "$last_stderr"

run_command multiple-functions 0 "$CLANG" "${common[@]}" \
  -Wc99-inline-static "$WORK/multiple-functions.c"
assert_count multiple-functions.diag 2 \
  'transitive state-binding risk' "$last_stderr"

run_command internal-immutable-forms 0 "$CLANG" "${common[@]}" \
  -Wc99-inline-static "$WORK/internal-immutable-forms.c"
assert_count internal-immutable-forms.diag 2 \
  'transitive state-binding risk' "$last_stderr"

run_command macro-header-location 0 "$CLANG" "${common[@]}" \
  -Wc99-inline-static "$WORK/macro-header-use.c"
assert_count macro-header-location.diag 1 \
  'mutable static or internal state' "$last_stderr"
assert_count macro-header-location.source 1 \
  'macro-header\.h:2:1: warning:' "$last_stderr"
assert_count macro-header-location.note 1 \
  'macro-defs\.h:2:14: note: expanded from macro' "$last_stderr"

run_command pragma-push-pop 0 "$CLANG" "${common[@]}" \
  -Wc99-inline-static "$WORK/pragma-push-pop.c"
assert_count pragma-push-pop.diag 1 \
  '\[-Wc99-inline-static\]' "$last_stderr"
assert_count pragma-push-pop.warned-function 1 \
  "C99 inline function 'warned_function'" "$last_stderr"
assert_count pragma-push-pop.ignored-function 0 \
  "C99 inline function 'ignored_function'" "$last_stderr"

run_command gnu-attr-early 0 "$CLANG" "${common[@]}" \
  -Wc99-inline-static "$WORK/gnu-attr-early.c"
assert_count gnu-attr-early.diag 0 \
  '\[-Wc99-inline-static\]' "$last_stderr"

run_command gnu-attr-definition 0 "$CLANG" "${common[@]}" \
  -Wc99-inline-static "$WORK/gnu-attr-definition.c"
assert_count gnu-attr-definition.diag 0 \
  '\[-Wc99-inline-static\]' "$last_stderr"

run_command gnu-attr-late 0 "$CLANG" "${common[@]}" \
  -Wc99-inline-static "$WORK/gnu-attr-late.c"
assert_count gnu-attr-late.native-ignore 1 \
  'attribute declaration must precede definition' "$last_stderr"
assert_count gnu-attr-late.static 1 \
  '\[-Wc99-inline-static\]' "$last_stderr"

run_command c23 0 "$CLANG" -std=c23 -Wno-static-local-in-inline \
  -Wc99-inline-static -fsyntax-only "$WORK/mutable-local.c"
assert_count c23.diag 1 '\[-Wc99-inline-static\]' "$last_stderr"

run_command o0 0 "$CLANG" "${common[@]}" -O0 -Wc99-inline-static \
  "$WORK/mutable-local.c"
assert_count o0.diag 1 '\[-Wc99-inline-static\]' "$last_stderr"

rm -f "$WORK/werror.o"
run_command werror 1 "$CLANG" -std=c11 -Wno-static-local-in-inline \
  -Werror=c99-inline-static -c "$WORK/mutable-local.c" -o "$WORK/werror.o"
assert_count werror.diag 1 '\[-Werror,-Wc99-inline-static\]' "$last_stderr"
assert_absent werror.no-object "$WORK/werror.o"

rm -f "$WORK/noerror.o"
run_command noerror 0 "$CLANG" -std=c11 -Wno-static-local-in-inline \
  -Werror=c99-inline-static -Wno-error=c99-inline-static \
  -c "$WORK/mutable-local.c" -o "$WORK/noerror.o"
assert_count noerror.diag 1 '\[-Wc99-inline-static\]' "$last_stderr"
assert_exists noerror.object "$WORK/noerror.o"

for immutable_case in const-internal function-internal string-literal; do
  run_command "immutable-werror-$immutable_case" 0 "$CLANG" "${common[@]}" \
    -Werror=c99-inline-static "$WORK/$immutable_case.c"
  assert_count "immutable-werror-$immutable_case.warning" 1 \
    '\[-Wc99-inline-static\]' "$last_stderr"
  assert_count "immutable-werror-$immutable_case.not-error" 0 \
    '\[-Werror,-Wc99-inline-static\]' "$last_stderr"
done

run_command mutable-global-werror 1 "$CLANG" "${common[@]}" -Werror \
  -Wc99-inline-static "$WORK/mutable-local.c"
assert_count mutable-global-werror.diag 1 \
  '\[-Werror,-Wc99-inline-static\]' "$last_stderr"

run_command immutable-global-werror 0 "$CLANG" "${common[@]}" -Werror \
  -Wc99-inline-static "$WORK/const-internal.c"
assert_count immutable-global-werror.warning 1 \
  '\[-Wc99-inline-static\]' "$last_stderr"
assert_count immutable-global-werror.not-error 0 \
  '\[-Werror,-Wc99-inline-static\]' "$last_stderr"

run_command immutable-noerror 0 "$CLANG" "${common[@]}" \
  -Werror=c99-inline-static -Wno-error=c99-inline-static \
  "$WORK/const-internal.c"
assert_count immutable-noerror.warning 1 \
  '\[-Wc99-inline-static\]' "$last_stderr"

run_command pragma-ignore 0 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/pragma-ignore.c"
assert_count pragma-ignore.diag 0 '\[-Wc99-inline-static\]' "$last_stderr"

run_command pragma-error 1 "$CLANG" "${common[@]}" -Wc99-inline-static \
  "$WORK/pragma-error.c"
assert_count pragma-error.diag 1 '\[-Werror,-Wc99-inline-static\]' "$last_stderr"

run_command pragma-error-immutable 0 "$CLANG" "${common[@]}" \
  -Wc99-inline-static "$WORK/pragma-error-immutable.c"
assert_count pragma-error-immutable.warning 1 \
  '\[-Wc99-inline-static\]' "$last_stderr"
assert_count pragma-error-immutable.not-error 0 \
  '\[-Werror,-Wc99-inline-static\]' "$last_stderr"

run_command immutable-after-pragma 0 "$CLANG" "${common[@]}" \
  -Werror=c99-inline-static "$WORK/immutable-after-pragma.c"
assert_count immutable-after-pragma.warning 1 \
  '\[-Wc99-inline-static\]' "$last_stderr"
assert_count immutable-after-pragma.not-error 0 \
  '\[-Werror,-Wc99-inline-static\]' "$last_stderr"

run_command immutable-header-after-pragma 0 "$CLANG" "${common[@]}" \
  -Werror=c99-inline-static "$WORK/immutable-header-use.c"
assert_count immutable-header-after-pragma.warning 1 \
  '\[-Wc99-inline-static\]' "$last_stderr"
assert_count immutable-header-after-pragma.not-error 0 \
  '\[-Werror,-Wc99-inline-static\]' "$last_stderr"

run_command immutable-between-pragmas 0 "$CLANG" "${common[@]}" \
  -Werror=c99-inline-static "$WORK/immutable-between-pragmas.c"
assert_count immutable-between-pragmas.warning 2 \
  '\[-Wc99-inline-static\]' "$last_stderr"
assert_count immutable-between-pragmas.not-error 0 \
  '\[-Werror,-Wc99-inline-static\]' "$last_stderr"

rm -f "$WORK/blocked.pch"
run_command pch-generate-blocked 1 "$CLANG" -std=c11 \
  -fc99-inline-fallback -x c-header "$WORK/pch.h" -o "$WORK/blocked.pch"
assert_count pch-generate-blocked.diag 1 \
  'not supported when generating or consuming a precompiled header' \
  "$last_stderr"
assert_absent pch-generate-blocked.no-pch "$WORK/blocked.pch"

rm -f "$WORK/base.pch"
run_command pch-generate-baseline 0 "$CLANG" -std=c11 \
  -Wno-static-local-in-inline -x c-header "$WORK/pch.h" -o "$WORK/base.pch"
assert_exists pch-generate-baseline.pch "$WORK/base.pch"

rm -f "$WORK/pch-use.o"
run_command pch-consume-blocked 1 "$CLANG" -std=c11 \
  -fc99-inline-fallback -include-pch "$WORK/base.pch" \
  -c "$WORK/pch-use.c" -o "$WORK/pch-use.o"
assert_count pch-consume-blocked.diag 1 \
  'not supported when generating or consuming a precompiled header' \
  "$last_stderr"
assert_absent pch-consume-blocked.no-object "$WORK/pch-use.o"

rm -f "$WORK/pch-chain.pch"
run_command pch-chain-blocked 1 "$CLANG" -cc1 -std=c11 \
  -fc99-inline-fallback -chain-include "$WORK/pch-chain.h" \
  -fsyntax-only "$WORK/pch-use.c"
assert_count pch-chain-blocked.diag 1 \
  'not supported when generating or consuming a precompiled header' \
  "$last_stderr"

run_command pch-direct-ast-blocked 1 "$CLANG" -cc1 -x ast "$WORK/base.pch" \
  -fc99-inline-fallback -fsyntax-only
assert_count pch-direct-ast-blocked.diag 1 \
  'not supported when generating or consuming a precompiled header' \
  "$last_stderr"

run_command pch-consume-fno-allowed 0 "$CLANG" -std=c11 \
  -fno-c99-inline-fallback -include-pch "$WORK/base.pch" \
  -fsyntax-only "$WORK/pch-use.c"
assert_count pch-consume-fno-allowed.diag 0 \
  'not supported when generating or consuming a precompiled header' \
  "$last_stderr"

rm -f "$WORK/pch-baseline-use.o"
run_command pch-consume-baseline 0 "$CLANG" -std=c11 \
  -Wno-static-local-in-inline -include-pch "$WORK/base.pch" \
  -c "$WORK/pch-use.c" -o "$WORK/pch-baseline-use.o"
assert_exists pch-consume-baseline.object "$WORK/pch-baseline-use.o"

rm -f "$WORK/cxx-base.pch"
run_command pch-cxx-generate-options 0 "$CLANG" -std=c++17 -Werror \
  -fc99-inline-fallback -Wc99-inline-fallback -Wc99-inline-static \
  -x c++-header "$WORK/pch-cxx.hpp" -o "$WORK/cxx-base.pch"
assert_count pch-cxx-generate-options.diag 0 \
  'c99-inline|unknown-warning-option|argument unused' "$last_stderr"
assert_exists pch-cxx-generate-options.pch "$WORK/cxx-base.pch"

rm -f "$WORK/cxx-pch-use.o"
run_command pch-cxx-consume-options 0 "$CLANG" -std=c++17 -Werror \
  -fc99-inline-fallback -Wc99-inline-fallback -Wc99-inline-static \
  -include-pch "$WORK/cxx-base.pch" -c "$WORK/pch-use.cpp" \
  -o "$WORK/cxx-pch-use.o"
assert_count pch-cxx-consume-options.diag 0 \
  'c99-inline|unknown-warning-option|argument unused|mismatch' "$last_stderr"
assert_exists pch-cxx-consume-options.object "$WORK/cxx-pch-use.o"

run_command pch-cxx-direct-ast-options 0 "$CLANG" -cc1 -x ast \
  "$WORK/cxx-base.pch" -fc99-inline-fallback -Wc99-inline-fallback \
  -Wc99-inline-static -Werror -fsyntax-only
assert_count pch-cxx-direct-ast-options.diag 0 \
  'c99-inline|unknown-warning-option|argument unused|mismatch' "$last_stderr"

run_command pch-cxx-chain-options 0 "$CLANG" -cc1 -x c++ -std=c++17 \
  -fc99-inline-fallback -Wc99-inline-fallback -Wc99-inline-static -Werror \
  -chain-include "$WORK/pch-cxx.hpp" -fsyntax-only "$WORK/pch-use.cpp"
assert_count pch-cxx-chain-options.diag 0 \
  'c99-inline|unknown-warning-option|argument unused|mismatch' "$last_stderr"

rm -f "$WORK/cxx-options-plain-use.o"
run_command pch-cxx-options-consume-plain 0 "$CLANG" -std=c++17 -Werror \
  -include-pch "$WORK/cxx-base.pch" -c "$WORK/pch-use.cpp" \
  -o "$WORK/cxx-options-plain-use.o"
assert_count pch-cxx-options-consume-plain.diag 0 \
  'c99-inline|unknown-warning-option|argument unused|mismatch' "$last_stderr"
assert_exists pch-cxx-options-consume-plain.object \
  "$WORK/cxx-options-plain-use.o"

rm -f "$WORK/cxx-plain.pch"
run_command pch-cxx-generate-plain 0 "$CLANG" -std=c++17 -Werror \
  -x c++-header "$WORK/pch-cxx.hpp" -o "$WORK/cxx-plain.pch"
assert_exists pch-cxx-generate-plain.pch "$WORK/cxx-plain.pch"

run_command pch-cxx-plain-consume-options 0 "$CLANG" -std=c++17 -Werror \
  -fc99-inline-fallback -Wc99-inline-fallback -Wc99-inline-static \
  -include-pch "$WORK/cxx-plain.pch" -fsyntax-only "$WORK/pch-use.cpp"
assert_count pch-cxx-plain-consume-options.diag 0 \
  'c99-inline|unknown-warning-option|argument unused|mismatch' "$last_stderr"

rm -f "$WORK/r8-r9-audit.o"
run_command r8-r9-audit-plus-static 0 "$CLANG" -std=c11 \
  -Wno-static-local-in-inline -fc99-inline-fallback \
  -Wc99-inline-fallback -Wc99-inline-static -c "$WORK/r8-r9.c" \
  -o "$WORK/r8-r9-audit.o"
assert_count r8-r9-audit-plus-static.static 1 \
  'mutable static or internal state' "$last_stderr"
assert_count r8-r9-audit-plus-static.exclusion 1 \
  "excluded: used,address-taken" "$last_stderr"
assert_count r8-r9-audit-plus-static.fallback-total 1 \
  '\[-Wc99-inline-fallback\]' "$last_stderr"
assert_count r8-r9-audit-plus-static.all-feature-diags 2 \
  '\[-Wc99-inline-(static|fallback)\]' "$last_stderr"

rm -f "$WORK/identity-baseline.o" "$WORK/identity-warning.o"
run_command static-warning-identity-baseline 0 "$CLANG" -std=c11 \
  -Wno-static-local-in-inline -c "$WORK/mutable-local.c" \
  -o "$WORK/identity-baseline.o"
run_command static-warning-identity-enabled 0 "$CLANG" -std=c11 \
  -Wno-static-local-in-inline -Wc99-inline-static \
  -c "$WORK/mutable-local.c" -o "$WORK/identity-warning.o"
assert_count static-warning-identity-enabled.diag 1 \
  '\[-Wc99-inline-static\]' "$last_stderr"
assert_files_equal static-warning-object-byte-identity \
  "$WORK/identity-baseline.o" "$WORK/identity-warning.o"

rm -f "$WORK/fallback.o"
run_command fallback-plus-static 0 "$CLANG" -std=c11 \
  -Wno-static-local-in-inline -fc99-inline-fallback -Wc99-inline-static \
  -c "$WORK/mutable-local.c" -o "$WORK/fallback.o"
assert_count fallback-plus-static.diag 1 '\[-Wc99-inline-static\]' "$last_stderr"
assert_exists fallback-plus-static.object "$WORK/fallback.o"
printf '%q ' readelf -Ws "$WORK/fallback.o" >> "$COMMANDS"
printf '> %q 2>&1\n' "$WORK/fallback.readelf" >> "$COMMANDS"
readelf -Ws "$WORK/fallback.o" > "$WORK/fallback.readelf" 2>&1
assert_count fallback-plus-static.symbol 1 \
  'FUNC +WEAK +HIDDEN.*f\.c99if$' \
  "$WORK/fallback.readelf"

{
  printf 'PHASE_2_DIAGNOSTICS_TOTAL=%d\n' "$total"
  printf 'PHASE_2_DIAGNOSTICS_PASS=%d\n' "$passed"
  printf 'PHASE_2_DIAGNOSTICS_FAIL=%d\n' "$failed"
} | tee "$SUMMARY"

if [[ "$failed" -ne 0 ]]; then
  exit 1
fi
