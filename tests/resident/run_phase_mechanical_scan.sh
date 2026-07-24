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
check section_reference design-phase-3-exists \
  rg -q '^### Phase 3:' "$ROOT/docs/design.md"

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
check phase_3_hook deferred-diagnostic-state-gate-present \
  rg -q 'hasAnyNonIgnoredDiagnosticState' "$ADDED"
check phase_3_hook lazy-ast-preservation-comment-present \
  rg -q 'preserves lazy AST' "$ADDED"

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

check phase_3_test diagnostics-total-159 \
  rg -q '^PHASE_2_DIAGNOSTICS_TOTAL=159$' \
  "$ROOT/docs/test_logs/phase_3_diagnostics_review_final/summary.txt"
check phase_3_test diagnostics-zero-failures \
  rg -q '^PHASE_2_DIAGNOSTICS_FAIL=0$' \
  "$ROOT/docs/test_logs/phase_3_diagnostics_review_final/summary.txt"

# 5. Phase 3 owns a native Clang lit suite and a full-suite regression record.
PHASE3_TESTS=(
  "$ROOT/llvm/clang/test/Driver/c99-inline-fallback.c"
  "$ROOT/llvm/clang/test/Sema/c99-inline-fallback-static.c"
  "$ROOT/llvm/clang/test/Sema/c99-inline-fallback-location.c"
  "$ROOT/llvm/clang/test/CodeGen/c99-inline-fallback.c"
  "$ROOT/llvm/clang/test/CodeGen/c99-inline-fallback-release.c"
  "$ROOT/llvm/clang/test/CodeGen/c99-inline-fallback-integration.c"
  "$ROOT/llvm/clang/test/PCH/c99-inline-fallback.c"
)
check phase_3_lit seven-native-test-files-present \
  bash -c 'for path; do [[ -f "$path" ]] || exit 1; done' _ \
  "${PHASE3_TESTS[@]}"
check phase_3_lit native-test-lines-at-least-500 \
  bash -c '[[ $(cat "$@" | wc -l) -ge 500 ]]' _ "${PHASE3_TESTS[@]}"
check phase_3_lit native-run-lines-at-least-130 \
  bash -c '[[ $(rg --no-filename "^// RUN:" "$@" | wc -l) -ge 130 ]]' _ \
  "${PHASE3_TESTS[@]}"
check phase_3_lit lazy-pch-deserialization-guard-covered \
  rg -q -- '-error-on-deserialized-decl=pch_c_function' \
  "$ROOT/llvm/clang/test/PCH/c99-inline-fallback.c"
check phase_3_lit warning-error-w-suppression-covered \
  rg -q -- '-Werror=c99-inline-static -w' \
  "$ROOT/llvm/clang/test/PCH/c99-inline-fallback.c"
check phase_3_lit diagnostic-state-history-covered \
  rg -q 'TEST_PRAGMA_HISTORY' \
  "$ROOT/llvm/clang/test/Sema/c99-inline-fallback-static.c"
check phase_3_lit global-tail-negative-windows-present \
  rg -q -- '--implicit-check-not' \
  "$ROOT/llvm/clang/test/CodeGen/c99-inline-fallback.c"
check phase_3_lit integration-vla-covered \
  rg -q 'vla-sizeof\.c' \
  "$ROOT/llvm/clang/test/CodeGen/c99-inline-fallback-integration.c"
check phase_3_lit integration-fortify-header-covered \
  rg -q '_FORTIFY_SOURCE' \
  "$ROOT/llvm/clang/test/CodeGen/c99-inline-fallback-integration.c"
check phase_3_lit integration-thin-lto-covered \
  rg -q -- '-flto=thin' \
  "$ROOT/llvm/clang/test/CodeGen/c99-inline-fallback-integration.c"
check phase_3_lit integration-archive-boundary-covered \
  rg -q 'libfallback\.a' \
  "$ROOT/llvm/clang/test/CodeGen/c99-inline-fallback-integration.c"
check phase_3_lit integration-canonical-reasons-covered \
  rg -q 'REASON-ALL' \
  "$ROOT/llvm/clang/test/CodeGen/c99-inline-fallback-integration.c"
check phase_3_lit integration-collision-covered \
  rg -q 'COLLISION-NOT: f\.c99if\.1' \
  "$ROOT/llvm/clang/test/CodeGen/c99-inline-fallback-integration.c"
check phase_3_lit spec-test-mapping-present \
  rg -q 'VLA/VM 48 格' "$ROOT/docs/phase_3_spec_test_mapping.md"
check phase_3_lit directed-seven-tests-pass \
  rg -q '^  Passed: 7 \(100\.00%\)$' \
  "$ROOT/docs/test_logs/phase_3_lit_review_fix_final2.log"
check phase_3_lit filecheck-mutation-gate-pass \
  rg -q '^MUTATION_GATE=PASS$' \
  "$ROOT/docs/test_logs/phase_3_filecheck_mutation_final3.log"
check phase_3_lit prior-five-regressions-pass \
  rg -q '^  Passed: 5 \(100\.00%\)$' \
  "$ROOT/docs/test_logs/phase_3_check_clang_regressions_review_final.log"
check phase_3_lit full-suite-total-47751 \
  rg -q '^Total Discovered Tests: 47751$' \
  "$ROOT/docs/test_logs/phase_3_check_clang_final_low_resource.log"
check phase_3_lit full-suite-only-eight-directory-watcher-failures \
  bash -c \
  '[[ $(rg -c "^  Clang-Unit :: ./AllClangUnitTests/DirectoryWatcherTest/" "$1") -eq 8 && $(rg -c "^  (Clang|Clang-Unit) ::" "$1") -eq 8 ]]' \
  _ "$ROOT/docs/test_logs/phase_3_check_clang_final_low_resource.log"
check phase_3_lit full-suite-summary-eight-failures \
  rg -q '^  Failed[[:space:]]+:[[:space:]]+8 \(0\.02%\)$' \
  "$ROOT/docs/test_logs/phase_3_check_clang_final_low_resource.log"
check phase_3_environment inotify-limit-recorded \
  rg -q '^fs\.inotify\.max_user_watches = 65536$' \
  "$ROOT/docs/test_logs/phase_3_inotify_inventory.log"
check phase_3_environment vscode-watch-pressure-recorded \
  awk '$1 >= 60000 && /code/ {found=1} END {exit !found}' \
  "$ROOT/docs/test_logs/phase_3_inotify_inventory.log"
check phase_3_environment directory-watcher-failure-reproduced \
  rg -q '^ 8 FAILED TESTS$' \
  "$ROOT/docs/test_logs/phase_3_directory_watcher_env_rerun.log"
check phase_3_environment inotify-limit-unchanged \
  rg -q '^RESTORED_MAX_USER_WATCHES=65536$' \
  "$ROOT/docs/test_logs/phase_3_directory_watcher_env_rerun.log"
check phase_3_delivery cumulative-patch-clean-apply-pass \
  rg -q '^PHASE3_R6_CLEAN_APPLY_CHECK=PASS$' \
  "$ROOT/docs/test_logs/phase_3_patch_clean_apply_review_final2.log"
check phase_3_delivery cumulative-patch-byte-compare-pass \
  rg -q '^PHASE3_STATE_BYTE_COMPARE=PASS$' \
  "$ROOT/docs/test_logs/phase_3_patch_clean_apply_review_final2.log"
check phase_3_delivery cumulative-patch-file-count-19 \
  rg -q '^PHASE3_FILE_COUNT=19$' \
  "$ROOT/docs/test_logs/phase_3_patch_clean_apply_review_final2.log"
check phase_3_delivery cumulative-patch-sha-current \
  bash -c \
  'sha=$(sha256sum "$1" | cut -d" " -f1); rg -q "^PHASE3_PATCH_SHA256=${sha}$" "$2"' \
  _ "$ROOT/patches/Codex-clang-phase3.patch" \
  "$ROOT/docs/test_logs/phase_3_patch_clean_apply_review_final2.log"

printf 'TOTAL_FAILURES=%s\n' "$FAILURES"
[[ "$FAILURES" -eq 0 ]]
