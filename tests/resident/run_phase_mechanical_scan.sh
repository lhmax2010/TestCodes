#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
RESULTS="${1:?usage: run_phase_mechanical_scan.sh RESIDENT_RESULTS}"
SPEC="$ROOT/docs/llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final.md"
MEMORY="$ROOT/docs/dev_memory/phase_0_baseline.md"
FAILURES=0

check() {
  local category=$1 description=$2
  shift 2
  printf 'CATEGORY=%s\nCHECK=%s\nCOMMAND=' "$category" "$description"
  printf ' %q' "$@"
  printf '\n'
  if "$@"; then
    printf 'RESULT=PASS\n\n'
  else
    printf 'RESULT=FAIL\n\n'
    FAILURES=$((FAILURES + 1))
  fi
}

printf 'phase_contract_mechanical_scan\n'
printf 'workspace=%s\nresults=%s\n\n' "$ROOT" "$RESULTS"

# 1. Baseline annotations: the two independently measured R6 tree hashes must
# remain recoverable from the hand-off memory.
check baseline_annotation llvm-r6-diff-sha-recorded \
  rg -q 670e0153a834df628505d61b800e4f72929f677fbaf159fd92db43c7379330bd \
  "$MEMORY"
check baseline_annotation gcc-r6-diff-sha-recorded \
  rg -q a3c0affb0ec6283aeccd8fb50c78d583ea85b9ff5168251a5155dd489b557b34 \
  "$MEMORY"

# 2. Section references used by the phase design are checked against actual
# frozen headings, instead of trusting prose references.
check section_reference spec-section-3.2-exists rg -q '^### 3\.2 ' "$SPEC"
check section_reference spec-section-3.4-exists rg -q '^### 3\.4 ' "$SPEC"
check section_reference spec-section-3.6-exists rg -q '^### 3\.6 ' "$SPEC"
check section_reference spec-section-5-exists rg -q '^## 5\.' "$SPEC"
check section_reference design-phase-2-exists \
  rg -q '^### Phase 2:' "$ROOT/docs/design.md"

# 3. Old hook/mechanism wording is forbidden only in added implementation
# lines. Existing unrelated LLVM uses are intentionally outside this scan.
ADDED="$RESULTS/mechanical_added_implementation_lines.txt"
git -C "$ROOT/llvm" diff -U0 -- \
  clang/include/clang/Basic \
  clang/include/clang/Driver/Options.td \
  clang/lib/Basic/Diagnostic.cpp \
  clang/lib/CodeGen/CodeGenModule.cpp \
  clang/lib/Driver/ToolChains/Clang.cpp \
  clang/lib/Frontend/CompilerInvocation.cpp \
  clang/lib/Frontend/FrontendAction.cpp \
  clang/lib/Sema/Sema.cpp |
  sed -n '/^+++ /d; s/^+//p' >"$ADDED"
check old_hook no-handle-translation-unit \
  bash -c '! rg -n "HandleTranslationUnit" "$1"' _ "$ADDED"
check old_hook no-rauw-or-replacement \
  bash -c '! rg -n "replaceAllUsesWith|RAUW" "$1"' _ "$ADDED"
check old_hook no-user-granularity-called-operand \
  bash -c '! rg -n "getCalledOperand\\(\\)[[:space:]]*==" "$1"' _ "$ADDED"
check old_hook release-finalizer-present \
  rg -q 'finalizeC99InlineFallbacks\(\*this\)' "$ADDED"
check old_hook per-use-callee-present \
  rg -q 'isCallee\(&U\)' "$ADDED"
check phase_2_hook tu-final-static-diagnostic-present \
  rg -q 'diagnoseC99InlineStaticState\(\*this\)' "$ADDED"
check phase_2_hook r7a-warning-only-without-state-mutation \
  rg -q 'setWarningOnly\(\)' "$ADDED"
check phase_2_hook pch-generation-guard-present \
  rg -q 'ProgramAction == frontend::GeneratePCH' "$ADDED"
check phase_2_hook pch-consumption-guard-present \
  rg -q 'ImplicitPCHInclude\.empty\(\)' "$ADDED"
check phase_2_hook pch-chain-guard-present \
  rg -q 'ChainedIncludes\.empty\(\)' "$ADDED"
check phase_2_hook pch-direct-ast-guard-present \
  rg -q 'RequestedC99InlineFallback.*getLangOpts\(\)\.CPlusPlus' "$ADDED"
check phase_2_hook r7a-transitive-risk-wording-present \
  rg -q 'transitive state-binding risk' "$ADDED"

# 4. Test IDs and frozen minimum row counts must be exact and unique.
declare -A EXPECTED=(
  [address_matrix]=44
  [vla_matrix]=48
  [warning_matrix]=76
  [release_matrix]=12
  [record_cells]=4
  [extra_contracts]=25
  [dual_compiler_contracts]=4
  [parity_matrix]=6
  [gnu_inline_matrix]=6
  [attribute_matrix]=32
  [targeted_matrix]=16
  [reason_matrix]=6
  [t21_scan]=5
)
for table in "${!EXPECTED[@]}"; do
  csv="$RESULTS/$table.csv"
  expected="${EXPECTED[$table]}"
  check test_id "$table-row-count-$expected" \
    bash -c '[[ $(($(wc -l <"$1") - 1)) -eq "$2" ]]' _ "$csv" "$expected"
  check test_id "$table-unique-ids" \
    bash -c '[[ $(tail -n +2 "$1" | cut -d, -f1 | sort | uniq -d | wc -l) -eq 0 ]]' \
    _ "$csv"
  check test_id "$table-zero-failures" \
    bash -c '! rg -q ",fail," "$1"' _ "$csv"
done

check phase_2_test diagnostics-total-159 \
  rg -q '^PHASE_2_DIAGNOSTICS_TOTAL=159$' \
  "$ROOT/docs/test_logs/phase_2_diagnostics_final9/summary.txt"
check phase_2_test diagnostics-zero-failures \
  rg -q '^PHASE_2_DIAGNOSTICS_FAIL=0$' \
  "$ROOT/docs/test_logs/phase_2_diagnostics_final9/summary.txt"

printf 'TOTAL_FAILURES=%s\n' "$FAILURES"
[[ "$FAILURES" -eq 0 ]]
