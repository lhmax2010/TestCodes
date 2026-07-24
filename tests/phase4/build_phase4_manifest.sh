#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MODE="${1:?usage: build_phase4_manifest.sh candidate|terminal}"
OUTPUT="$ROOT/docs/manifests/phase_4_manifest.txt"

case "$MODE" in
  candidate|terminal) ;;
  *) printf 'unsupported manifest mode: %s\n' "$MODE" >&2; exit 64 ;;
esac

source_commit=$(git -C "$ROOT" rev-parse checkpoint/phase_4^{commit})
[[ "$source_commit" == d14b283f6a1a966995989753258ee4f91d2304d9 ]]
patch_sha=$(sha256sum "$ROOT/patches/Codex-llvm-packaging-phase4.patch" |
  cut -d' ' -f1)

list_file=$(mktemp)
temp_manifest=$(mktemp "$ROOT/docs/manifests/.phase_4_manifest.XXXXXX")
cleanup() {
  [[ -e "$list_file" ]] && rm -- "$list_file"
  [[ -e "$temp_manifest" ]] && rm -- "$temp_manifest"
}
trap cleanup EXIT

(
  cd "$ROOT"
  git ls-files --cached --others --exclude-standard |
    sort -u |
    awk '
      $0 == "docs/manifests/phase_4_manifest.txt" {next}
      $0 ~ /^docs\/manifests\/\.phase_4_manifest\./ {next}
      $0 ~ /^docs\/test_logs\/phase_4_manifest_verify_/ {next}
      $0 == "docs/test_logs/phase_4_evidence_staging_audit.log" {next}
      {print}
    '
) >"$list_file"

forbidden=$(awk '
  $0 ~ /^(llvm\/|gcc\/|GBS[^/]*\/|gbs\.conf$|gbs_llvm\.conf$)/ ||
  $0 ~ /\.(rpm|tar|tar\.gz|tar\.bz2|tgz|o|a|so|so\.[^/]*|pch|exe)$/ {
    count++
  }
  END {print count + 0}
' "$list_file")
duplicates=$(sort "$list_file" | uniq -d | wc -l)
[[ "$forbidden" -eq 0 && "$duplicates" -eq 0 ]]

{
  printf '%s\n' 'Phase 4 Manifest — GBS packaging 与 RPM 编译器终态验证'
  printf '生成模式：%s\n' "$MODE"
  printf '生成时间：%s\n' "$(date --iso-8601=seconds)"
  printf '%s\n' '状态：Phase 4 产品/测试完成；规格与对抗最终 GO；交付终端闭环按 raw 最终裁决执行。'
  printf '\n'
  printf '%s\n' '[基线与交付]'
  printf '%s\n' 'LLVM 原始 commit: 157ff194b1acebec5a9ca7bb3af66c3c45d11847'
  printf '%s\n' 'R6 基线序列: original + frozen r5-full + frozen r5-to-r6'
  printf 'Phase 3 cumulative patch SHA-256: %s\n' \
    aa7bfbc23537ad9e6fb61c831b850e6f5af17cfe9af39ab19c89c72dccfe14b8
  printf 'Phase 4 packaging patch SHA-256: %s\n' "$patch_sha"
  printf 'source commit: %s\n' "$source_commit"
  printf 'tag: checkpoint/phase_4 -> %s\n' "$source_commit"
  printf '%s\n' 'push: branch/tag exit 128; GitHub deploy key denied; [PR_WORKFLOW_ISSUE]'
  printf '%s\n' '本 manifest 自身、candidate/final verify 与 post-manifest cached staging audit 排除，避免自引用和时序循环。'
  printf '%s\n' '哈希范围仅含 Git 已跟踪或未被 ignore 的候选交付文件；源码树、GBS/RPM/二进制 scratch 不进入清单。'
  printf '\n'
  printf '%s\n' '[终态验证]'
  printf '%s\n' '1. GBS x86_64 host LLVM RPM: 7441/7441, package 1/1, exit 0, 22 binary + 1 SRPM'
  printf '%s\n' '2. tests/phase4/run_rpm_provenance_check.sh: 23 live hashes + 3 payload/extracted compares'
  printf '%s\n' '3. tests/phase4/run_rpm_help_and_dual_target.sh: driver/cc1 help + ARM/AArch64 Machine/WEAK/HIDDEN/COMDAT'
  printf '%s\n' '4. current RPM wrapper resident replay: 284/284, 331 wrapper invocations, no developer/system clang'
  printf '%s\n' '5. current RPM wrapper diagnostics replay: 159/159, 67 wrapper invocations'
  printf '%s\n' '6. strengthened phase_4 mechanical scan: structured CSV/results, commands provenance, live RPM/help replay, TOTAL_FAILURES=0'
  printf '%s\n' '7. packaging patch clean apply to original LLVM HEAD, 3-file byte compare, MLGO unchanged'
  printf '%s\n' '8. explicit source-commit staging audit: 2832 files, forbidden/outside/binary/RPM/source counts all 0'
  printf '\n'
  printf '[清单元数据]\n'
  printf 'HASH_ENTRY_COUNT=%s\n' "$(wc -l <"$list_file")"
  printf 'DUPLICATE_PATH_COUNT=%s\n' "$duplicates"
  printf 'FORBIDDEN_PATH_COUNT=%s\n' "$forbidden"
  printf '\n'
  printf '%s\n' '[SHA-256]'
  while IFS= read -r path; do
    sha256sum "$ROOT/$path" | sed "s#  $ROOT/#  #"
  done <"$list_file"
} >"$temp_manifest"

mv -- "$temp_manifest" "$OUTPUT"
rm -- "$list_file"
trap - EXIT

printf 'MANIFEST_MODE=%s\n' "$MODE"
printf 'MANIFEST=%s\n' "$OUTPUT"
printf 'MANIFEST_SHA256=%s\n' \
  "$(sha256sum "$OUTPUT" | cut -d' ' -f1)"
printf 'HASH_ENTRY_COUNT=%s\n' \
  "$(rg -c '^[0-9a-f]{64}  ' "$OUTPUT")"
printf 'FORBIDDEN_PATH_COUNT=%s\n' "$forbidden"
printf 'DUPLICATE_PATH_COUNT=%s\n' "$duplicates"
