#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
RPM_REPO="${1:?usage: run_rpm_provenance_check.sh RPM_REPO RPM_ROOT HASH_LOG}"
RPM_ROOT="${2:?usage: run_rpm_provenance_check.sh RPM_REPO RPM_ROOT HASH_LOG}"
HASH_LOG="${3:?usage: run_rpm_provenance_check.sh RPM_REPO RPM_ROOT HASH_LOG}"
WRAPPER="$ROOT/tests/phase4/rpm-clang-wrapper.sh"
RESIDENT_RUNNER="$ROOT/tests/resident/run_phase_matrix.sh"
DIAGNOSTICS_RUNNER="$ROOT/tests/diagnostics/run_phase2_diagnostics.sh"
HELP_RUNNER="$ROOT/tests/phase4/run_rpm_help_and_dual_target.sh"

CLANG_RPM="$RPM_REPO/RPMS/clang-21.1.1-1.x86_64.rpm"
LIBLLVM_RPM="$RPM_REPO/RPMS/libllvm-21.1.1-1.x86_64.rpm"

payload_digest() {
  local rpm_path=$1 payload_path=$2
  rpm -qp --dump "$rpm_path" |
    awk -v path="$payload_path" '$1 == path {print $4; found = 1}
      END {exit !found}'
}

compare_payload() {
  local rpm_path=$1 payload_path=$2 extracted_path=$3 label=$4
  local expected actual
  expected=$(payload_digest "$rpm_path" "$payload_path")
  actual=$(sha256sum "$extracted_path" | cut -d' ' -f1)
  [[ "$actual" == "$expected" ]]
  printf '%s_PAYLOAD_SHA256=%s\n' "$label" "$expected"
  printf '%s_EXTRACTED_SHA256=%s\n' "$label" "$actual"
  printf '%s_PAYLOAD_COMPARE=PASS\n' "$label"
}

printf '%s\n' 'PHASE4_RPM_PROVENANCE_CHECK'
printf 'RPM_REPO=%s\nRPM_ROOT=%s\nHASH_LOG=%s\n' \
  "$RPM_REPO" "$RPM_ROOT" "$HASH_LOG"

mapfile -t hash_lines < <(rg '^[0-9a-f]{64}  ' "$HASH_LOG")
[[ "${#hash_lines[@]}" -eq 23 ]]
[[ "$(printf '%s\n' "${hash_lines[@]}" | awk '{print $2}' | sort -u | wc -l)" -eq 23 ]]
[[ "$(printf '%s\n' "${hash_lines[@]}" | rg -c '/RPMS/')" -eq 22 ]]
[[ "$(printf '%s\n' "${hash_lines[@]}" | rg -c '/SRPMS/')" -eq 1 ]]
printf '%s\n' "${hash_lines[@]}" | (cd "$ROOT" && sha256sum -c --quiet)
printf '%s\n' 'RPM_HASH_ENTRY_COUNT=23' 'RPM_HASH_UNIQUE_PATHS=23'
printf '%s\n' 'RPM_BINARY_COUNT=22' 'RPM_SOURCE_COUNT=1'
printf '%s\n' 'RPM_SHA256_CHECK=PASS'

[[ "$(find "$RPM_REPO/RPMS" -maxdepth 1 -type f -name '*.rpm' | wc -l)" -eq 22 ]]
[[ "$(find "$RPM_REPO/SRPMS" -maxdepth 1 -type f -name '*.rpm' | wc -l)" -eq 1 ]]
printf '%s\n' 'RPM_REPO_FILE_COUNT=PASS'

compare_payload "$CLANG_RPM" /usr/bin/clang-21 \
  "$RPM_ROOT/usr/bin/clang-21" CLANG
compare_payload "$CLANG_RPM" /usr/lib64/libclang-cpp.so.21.1 \
  "$RPM_ROOT/usr/lib64/libclang-cpp.so.21.1" LIBCLANG_CPP
compare_payload "$LIBLLVM_RPM" /usr/lib64/libLLVM.so.21.1 \
  "$RPM_ROOT/usr/lib64/libLLVM.so.21.1" LIBLLVM

[[ "$(rg -c 'exec "\$RPM_CLANG_ROOT/usr/bin/clang"' "$WRAPPER")" -eq 2 ]]
! rg -q 'llvm-build/bin/clang|exec "/usr/bin/clang"' "$WRAPPER"
printf '%s\n' 'WRAPPER_TWO_RPM_EXEC_PATHS=PASS'

printf 'CLANG_RPM_SHA256=%s\n' "$(sha256sum "$CLANG_RPM" | cut -d' ' -f1)"
for script_path in \
  "$WRAPPER" "$RESIDENT_RUNNER" "$DIAGNOSTICS_RUNNER" "$HELP_RUNNER"; do
  printf 'SCRIPT_SHA256=%s  %s\n' \
    "$(sha256sum "$script_path" | cut -d' ' -f1)" \
    "${script_path#"$ROOT/"}"
done
printf '%s\n' 'RPM_PROVENANCE_EXIT=0'
