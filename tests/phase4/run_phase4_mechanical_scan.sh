#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PACKAGING="$ROOT/llvm/packaging"
LOGS="$ROOT/docs/test_logs"
RESIDENT="$LOGS/phase_4_rpm_resident_review_fix"
DIAGNOSTICS="$LOGS/phase_4_rpm_diagnostics_review_fix"
HELP_LOG="$LOGS/phase_4_rpm_help_and_dual_target_review_fix.log"
RPM_REPO="$ROOT/GBS-PHASE4-Codex/buildroots/x86_64/local/repos/tizen_unified_standard/x86_64"
RPM_ROOT="$ROOT/GBS-PHASE4-Codex/rpm-root-x86_64"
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

live_help_replay() {
  local temp_parent work status=0
  temp_parent=$(mktemp -d "${TMPDIR:-/tmp}/phase4-help-replay.XXXXXX")
  work="$temp_parent/work"
  "$ROOT/tests/phase4/run_rpm_help_and_dual_target.sh" \
    "$RPM_ROOT" "$work" || status=$?
  [[ "$temp_parent" == "${TMPDIR:-/tmp}"/phase4-help-replay.* ]]
  rm -r -- "$temp_parent"
  return "$status"
}

printf 'phase_4_mechanical_scan\n'
printf 'workspace=%s\n\n' "$ROOT"

# The frozen operation package defines one x86_64 host LLVM RPM containing
# both ARM and AArch64 backends.  It does not require native LLVM RPMs for
# each target architecture.
check architecture llvm-host-rpm-built-once \
  rg -q 'x86_64 host compiler and contains both ARM and AArch64 backends' \
  "$ROOT/docs/llvm_optimize_docs/operation-package/README.md"
check architecture llvm-manual-command-uses-x86_64 \
  awk '/gbs .* build -A x86_64/ {command = NR}
       /--spec llvm\.spec/ {
         if (command && NR - command <= 2)
           ok = 1
       }
       END {exit !ok}' \
  "$ROOT/docs/llvm_optimize_docs/operation-package/run-manual-gbs-build.sh"

# Only the two cumulative product patches may be added to the existing
# packaging recipe.  MLGO payloads are frozen dirty-state exclusions.
check packaging patch0-is-frozen-r6 \
  awk '$1 == "Patch0:" {ok = ($2 == "clang-c99-inline-fallback-r6-full.patch")}
       END {exit !ok}' "$PACKAGING/llvm.spec"
check packaging patch1-is-phase3-cumulative \
  awk '$1 == "Patch1:" {ok = ($2 == "Codex-clang-phase3.patch")}
       END {exit !ok}' "$PACKAGING/llvm.spec"
check packaging patches-applied-in-order \
  awk '/^%patch0 -p1$/ {p0 = NR}
       /^%patch1 -p1$/ {p1 = NR}
       END {exit !(p0 && p1 && p0 < p1)}' "$PACKAGING/llvm.spec"
check packaging patch0-byte-identical \
  cmp -s "$PACKAGING/clang-c99-inline-fallback-r6-full.patch" \
  "$ROOT/docs/llvm_optimize_docs/operation-package/sources/llvm-21.1.1-1/clang-c99-inline-fallback-r6-full.patch"
check packaging patch1-byte-identical \
  cmp -s "$PACKAGING/Codex-clang-phase3.patch" \
  "$ROOT/patches/Codex-clang-phase3.patch"
check packaging mlgo-arm-unchanged \
  bash -c '[[ $(sha256sum "$1" | cut -d" " -f1) == "$2" ]]' _ \
  "$PACKAGING/mlgo_arm_model.tar.gz" \
  dd468cce897c7f578b38668e9d869c6785f3fdbcf97879fd7775b430bd0a3a9a
check packaging mlgo-aarch64-unchanged \
  bash -c '[[ $(sha256sum "$1" | cut -d" " -f1) == "$2" ]]' _ \
  "$PACKAGING/mlgo_aarch_model.tar.gz" \
  76f896dfdce3fa19d0ed467554ed3a643f062f52b4a4db81f576d04c469014a1
check packaging mlgo-x86-unchanged \
  bash -c '[[ $(sha256sum "$1" | cut -d" " -f1) == "$2" ]]' _ \
  "$PACKAGING/mlgo_x86_model.tar.gz" \
  6c221a08aa63f80c3d82713ba968125797f16351c258a174fc0eec6fdffdbf43
check packaging only-three-expected-paths-dirty \
  bash -c \
  'actual=$(git -C "$1" status --short packaging | sort)
   expected=$(printf "%s\n" \
     " M packaging/llvm.spec" \
     "?? packaging/Codex-clang-phase3.patch" \
     "?? packaging/clang-c99-inline-fallback-r6-full.patch" | sort)
   [[ "$actual" == "$expected" ]]' _ "$ROOT/llvm"
for marker in \
  PACKAGING_DIFF_CHECK=PASS \
  PACKAGING_PATCH_ASSETS_BYTE_IDENTICAL=PASS \
  ORIGINAL_TO_R6_TO_PHASE3_APPLY=PASS \
  FINAL_SOURCE_BYTE_COMPARE=PASS \
  FINAL_SOURCE_FILE_COUNT=19 \
  MLGO_MODEL_ASSETS_UNCHANGED=PASS; do
  check packaging "validation-$marker" \
    rg -q "^${marker}$" "$LOGS/phase_4_packaging_patch_validation.log"
done

check delivery packaging-patch-sha-current \
  bash -c \
  'sha=$(sha256sum "$1" | cut -d" " -f1); rg -q "^PACKAGING_PATCH_SHA256=${sha}$" "$2"' \
  _ "$ROOT/patches/Codex-llvm-packaging-phase4.patch" \
  "$LOGS/phase_4_packaging_export.log"
check delivery packaging-patch-has-three-files \
  rg -q '^PACKAGING_DIFF_FILES=3$' "$LOGS/phase_4_packaging_export.log"
check delivery packaging-clean-apply-pass \
  rg -q '^PACKAGING_CLEAN_APPLY_CHECK=PASS$' \
  "$LOGS/phase_4_packaging_clean_apply_final.log"
check delivery packaging-byte-compare-pass \
  rg -q '^PACKAGING_STATE_BYTE_COMPARE=PASS$' \
  "$LOGS/phase_4_packaging_clean_apply_final.log"
check delivery packaging-clean-apply-three-files \
  rg -q '^PACKAGING_CHANGED_FILE_COUNT=3$' \
  "$LOGS/phase_4_packaging_clean_apply_final.log"
check delivery packaging-clean-apply-sha-current \
  bash -c \
  'sha=$(sha256sum "$1" | cut -d" " -f1); rg -q "^PACKAGING_PATCH_SHA256=${sha}$" "$2"' \
  _ "$ROOT/patches/Codex-llvm-packaging-phase4.patch" \
  "$LOGS/phase_4_packaging_clean_apply_final.log"
for ignored_path in GBS-PHASE4-Codex gbs.conf gbs_llvm.conf llvm gcc; do
  check delivery "$ignored_path-is-ignored" \
    git -C "$ROOT" check-ignore -q "$ignored_path"
done
for arch in armv7l aarch64 x86_64; do
  check gbs_export "$arch-export-exit-zero" \
    rg -q "^${arch}_EXIT=0$" "$LOGS/phase_4_gbs_export_summary.log"
done

# The RPM itself and every downstream assertion must come from the successful
# GBS result, not from the developer-tree compiler.
check gbs_build x86_64-package-built \
  rg -q '^=== Total succeeded built packages: \(1\) ===$' \
  "$LOGS/phase_4_gbs_x86_64_build.log"
check gbs_build x86_64-build-exit-zero \
  rg -q '^GBS_BUILD_EXIT=0$' "$LOGS/phase_4_gbs_x86_64_build.log"
check gbs_build bounded-four-workers \
  rg -q '^COMMAND=.*nice -n15 .*mlgo_build_jobs=4 .*_smp_mflags=-j4 ' \
  "$LOGS/phase_4_gbs_x86_64_build.log"
check rpm_artifact twenty-three-rpm-hashes \
  bash -c '[[ $(rg -c "^[0-9a-f]{64}  " "$1") -eq 23 ]]' _ \
  "$LOGS/phase_4_gbs_x86_64_rpm_sha256.log"
check rpm_artifact clang-rpm-hash-recorded \
  rg -q '^074ca9b63342338d0291c55e7b8a26490e5a6af4a377ab3162c93cedb24bb248  .*clang-21\.1\.1-1\.x86_64\.rpm$' \
  "$LOGS/phase_4_gbs_x86_64_rpm_sha256.log"
check rpm_artifact live-rpm-payload-and-extraction-provenance \
  "$ROOT/tests/phase4/run_rpm_provenance_check.sh" \
  "$RPM_REPO" "$RPM_ROOT" \
  "$LOGS/phase_4_gbs_x86_64_rpm_sha256.log"
check rpm_runtime extracted-clang-version-21 \
  rg -q 'clang version 21\.1\.1' "$LOGS/phase_4_rpm_runtime_dependencies.log"
check rpm_runtime all-dynamic-dependencies-resolved \
  bash -c '! rg -q "not found" "$1"' _ \
  "$LOGS/phase_4_rpm_runtime_dependencies.log"
check rpm_help driver-option-visible \
  rg -q '^DRIVER_HELP_OPTION=PASS$' \
  "$HELP_LOG"
check rpm_help cc1-option-visible \
  rg -q '^CC1_HELP_OPTION=PASS$' \
  "$HELP_LOG"
check dual_target armv7l-object-pass \
  rg -q '^ARMV7L_TARGET_OBJECT=PASS$' \
  "$HELP_LOG"
check dual_target aarch64-object-pass \
  rg -q '^AARCH64_TARGET_OBJECT=PASS$' \
  "$HELP_LOG"
check dual_target armv7l-comdat-pass \
  rg -q '^ARMV7L_COMDAT_GROUP=PASS$' "$HELP_LOG"
check dual_target aarch64-comdat-pass \
  rg -q '^AARCH64_COMDAT_GROUP=PASS$' "$HELP_LOG"
check dual_target aggregate-exit-zero \
  rg -q '^DUAL_TARGET_EXIT=0$' "$HELP_LOG"
check dual_target replay-commands-recorded \
  bash -c \
  '[[ $(rg -c "^COMMAND=" "$1") -eq 8 ]] &&
   [[ $(rg -c "^COMMAND=RPM_CLANG_ROOT=.*rpm-root-x86_64 RPM_CLANG_TARGET=" "$1") -eq 4 ]] &&
   [[ $(rg -c "Machine:[[:space:]]+(ARM|AArch64)$" "$1") -eq 2 ]] &&
   [[ $(rg -c "FUNC[[:space:]]+WEAK[[:space:]]+HIDDEN.*f\\.c99if$" "$1") -eq 2 ]] &&
   [[ $(rg -c "COMDAT group section .*\\[f\\.c99if\\] contains" "$1") -eq 2 ]]' \
  _ "$HELP_LOG"
check dual_target rpm-clang-sha-is-live-extracted-file \
  bash -c \
  'sha=$(sha256sum "$1/usr/bin/clang-21" | cut -d" " -f1)
   rg -q "^RPM_CLANG_SHA256=${sha}$" "$2"' \
  _ "$RPM_ROOT" "$HELP_LOG"
check dual_target live-runner-replay live_help_replay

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
  csv="$RESIDENT/$table.csv"
  expected="${EXPECTED[$table]}"
  check rpm_resident "$table-exact-header" \
    bash -c '[[ $(head -n 1 "$1") == "id,status,detail" ]]' _ "$csv"
  check rpm_resident "$table-row-count-$expected" \
    bash -c '[[ $(($(wc -l <"$1") - 1)) -eq "$2" ]]' _ "$csv" "$expected"
  check rpm_resident "$table-unique-nonempty-ids" \
    awk -F, \
    'NR == 1 {next}
     $1 == "" {bad = 1}
     seen[$1]++ {bad = 1}
     END {exit bad}' "$csv"
  if [[ "$table" == targeted_matrix ]]; then
    check rpm_resident targeted-matrix-exact-status-contract \
      awk -F, \
      'NR == 1 {next}
       $2 == "pass" {passes++; next}
       $2 == "record" {
         records++
         allowed[$1]++
         next
       }
       {bad = 1}
       END {
         for (key in allowed)
           keys++
         exit bad || passes != 12 || records != 4 ||
           allowed["gcc/main_plain"] != 1 ||
           allowed["gcc/main_recursive"] != 1 ||
           allowed["clang/main_plain"] != 1 ||
           allowed["clang/main_recursive"] != 1 ||
           keys != 4
       }' "$csv"
  else
    check rpm_resident "$table-all-status-pass" \
      awk -F, 'NR > 1 && $2 != "pass" {bad = 1} END {exit bad}' "$csv"
  fi
done
check rpm_resident aggregate-exactly-284-rows \
  bash -c \
  'total=0
   for csv in "$1"/*.csv; do
     total=$((total + $(wc -l <"$csv") - 1))
   done
   [[ "$total" -eq 284 ]]' _ "$RESIDENT"
check rpm_resident exact-command-count-700 \
  bash -c '[[ $(wc -l <"$1") -eq 700 ]]' _ "$RESIDENT/commands.log"
check rpm_resident exact-wrapper-invocations-331 \
  bash -c '[[ $(rg -c "tests/phase4/rpm-clang-wrapper\\.sh" "$1") -eq 331 ]]' \
  _ "$RESIDENT/commands.log"
check rpm_resident no-developer-or-system-clang \
  bash -c \
  '! rg -q "llvm-build/bin/clang|(^|[[:space:]])/usr/bin/clang([[:space:]]|$)" "$1"' \
  _ "$RESIDENT/commands.log"
check rpm_resident wrapper-sha-current \
  bash -c \
  'sha=$(sha256sum "$1" | cut -d" " -f1)
   rg -q "^WRAPPER_SHA256=${sha}$" "$2"' \
  _ "$ROOT/tests/phase4/rpm-clang-wrapper.sh" \
  "$LOGS/phase_4_rpm_resident_review_fix_console.log"
check rpm_resident runner-sha-current \
  bash -c \
  'sha=$(sha256sum "$1" | cut -d" " -f1)
   rg -q "^RUNNER_SHA256=${sha}$" "$2"' \
  _ "$ROOT/tests/resident/run_phase_matrix.sh" \
  "$LOGS/phase_4_rpm_resident_review_fix_console.log"
check rpm_resident clang-sha-current \
  bash -c \
  'sha=$(sha256sum "$1/usr/bin/clang-21" | cut -d" " -f1)
   rg -q "^RPM_CLANG_SHA256=${sha}$" "$2"' \
  _ "$RPM_ROOT" "$LOGS/phase_4_rpm_resident_review_fix_console.log"
check rpm_resident aggregate-exit-zero \
  rg -q '^RPM_RESIDENT_EXIT=0$' \
  "$LOGS/phase_4_rpm_resident_review_fix_console.log"

check rpm_diagnostics exact-results-header \
  bash -c '[[ $(head -n 1 "$1") == "status,name,detail" ]]' \
  _ "$DIAGNOSTICS/results.csv"
check rpm_diagnostics exact-159-pass-rows \
  awk -F, \
  'NR == 1 {next}
   $1 != "PASS" || $2 == "" {bad = 1}
   seen[$2]++ {bad = 1}
   END {
     for (key in seen)
       keys++
     exit bad || NR - 1 != 159 || keys != 159
   }' \
  "$DIAGNOSTICS/results.csv"
check rpm_diagnostics exact-wrapper-invocations-67 \
  bash -c '[[ $(rg -c "tests/phase4/rpm-clang-wrapper\\.sh" "$1") -eq 67 ]]' \
  _ "$DIAGNOSTICS/commands.log"
check rpm_diagnostics no-developer-or-system-clang \
  bash -c \
  '! rg -q "llvm-build/bin/clang|(^|[[:space:]])/usr/bin/clang([[:space:]]|$)" "$1"' \
  _ "$DIAGNOSTICS/commands.log"
check rpm_diagnostics summary-matches-recomputed-results \
  bash -c \
  'rg -q "^PHASE_2_DIAGNOSTICS_TOTAL=159$" "$1" &&
   rg -q "^PHASE_2_DIAGNOSTICS_PASS=159$" "$1" &&
   rg -q "^PHASE_2_DIAGNOSTICS_FAIL=0$" "$1"' \
  _ "$DIAGNOSTICS/summary.txt"
check rpm_diagnostics wrapper-sha-current \
  bash -c \
  'sha=$(sha256sum "$1" | cut -d" " -f1)
   rg -q "^WRAPPER_SHA256=${sha}$" "$2"' \
  _ "$ROOT/tests/phase4/rpm-clang-wrapper.sh" \
  "$LOGS/phase_4_rpm_diagnostics_review_fix_console.log"
check rpm_diagnostics runner-sha-current \
  bash -c \
  'sha=$(sha256sum "$1" | cut -d" " -f1)
   rg -q "^RUNNER_SHA256=${sha}$" "$2"' \
  _ "$ROOT/tests/diagnostics/run_phase2_diagnostics.sh" \
  "$LOGS/phase_4_rpm_diagnostics_review_fix_console.log"
check rpm_diagnostics clang-sha-current \
  bash -c \
  'sha=$(sha256sum "$1/usr/bin/clang-21" | cut -d" " -f1)
   rg -q "^RPM_CLANG_SHA256=${sha}$" "$2"' \
  _ "$RPM_ROOT" "$LOGS/phase_4_rpm_diagnostics_review_fix_console.log"
check rpm_diagnostics top-level-command-recorded \
  rg -q '^COMMAND=RPM_CLANG_ROOT=.*rpm-root-x86_64 .*run_phase2_diagnostics\.sh ' \
  "$LOGS/phase_4_rpm_diagnostics_review_fix_console.log"
check rpm_diagnostics failed-wrapper-run-preserved \
  rg -q '^PHASE_2_DIAGNOSTICS_FAIL=4$' \
  "$LOGS/phase_4_rpm_diagnostics_final/summary.txt"
check rpm_diagnostics cc1-resource-dir-uses-separate-argument \
  rg -q -- '-resource-dir "\$resource_dir"' \
  "$ROOT/tests/phase4/rpm-clang-wrapper.sh"

check resource_attribution unique-root-cause-not-overclaimed \
  rg -q '^UNIQUE_ROOT_CAUSE=UNDETERMINED_FROM_POST_HOC_SNAPSHOT$' \
  "$LOGS/phase_4_resource_attribution_review_fix.log"
check resource_attribution phase4-gbs-possible-contributor-recorded \
  rg -q '^POSSIBLE_ADDITIONAL_CONTRIBUTOR=phase_4 LLVM GBS ran 4326 seconds at ninja -j4 before the user report$' \
  "$LOGS/phase_4_resource_attribution_review_fix.log"
check resource_attribution no-build-process-at-corrected-snapshot \
  rg -q '^CURRENT_BUILD_PROCESS_COUNT=0$' \
  "$LOGS/phase_4_resource_attribution_review_fix.log"

printf 'TOTAL_FAILURES=%s\n' "$FAILURES"
[[ "$FAILURES" -eq 0 ]]
