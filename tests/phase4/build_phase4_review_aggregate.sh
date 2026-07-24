#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUTPUT="$ROOT/docs/review/phase_4_review_result.md"
RAW_FILES=(
  "$ROOT/docs/review/raw/phase_4_spec_review.md"
  "$ROOT/docs/review/raw/phase_4_adversarial_review.md"
  "$ROOT/docs/review/raw/phase_4_delivery_review.md"
)

for raw_file in "${RAW_FILES[@]}"; do
  [[ -s "$raw_file" ]]
  rg -q 'Prompt|PROMPT' "$raw_file"
  rg -q 'Raw Feedback|原始反馈|最终裁决|最终结论' "$raw_file"
done

temp_file=$(mktemp "$ROOT/docs/review/.phase_4_review_result.XXXXXX")
cleanup() {
  [[ -e "$temp_file" ]] && rm -- "$temp_file"
}
trap cleanup EXIT

{
  printf '%s\n' '# Phase 4 独立审查原始记录'
  printf '\n'
  printf '%s\n' \
    '说明：三名 subagent 的 prompt、首次反馈和原发现方复审均由代理直接写入' \
    '`docs/review/raw/`。本文件先登记审查策略与处置，再按固定顺序机械拼接' \
    'raw；附录字节不由主代理改写，最终裁定以每路 raw 的最后一轮结论为准。'
  printf '\n'
  printf '%s\n' '## 审查策略'
  printf '\n'
  printf '%s\n' \
    '1. 规格/packaging：攻击冻结架构模型、Patch0/Patch1 顺序、MLGO 隔离与 PR-4 范围；' \
    '2. 对抗/测试：攻击 RPM provenance、wrapper 可变路径、CSV/日志假绿、双目标和资源归因；' \
    '3. 交付/证据：攻击禁传 staging、clean apply、commit/tag/push、manifest 与递归哈希。'
  printf '\n'
  printf '%s\n' '## 处置登记'
  printf '\n'
  printf '%s\n' \
    '- 规格 MINOR：修正“双方架构构建”笔误；冻结 design 的 R6 与控制工单 R7 命名漂移按 design 自身“细节以附件 B 为准”处理，实际执行更严格 R7/284，原发现方终审 GO。' \
    '- 对抗 MAJOR P4-A1：机械门禁由 grep PASS 强化为实际 RPM/SRPM sha256、payload/extracted 比较、CSV/results 结构重算、commands 编译器路径检查和现场双目标重放；原发现方终审 GO。' \
    '- 对抗 MINOR P4-A2/A3/A4：当前 wrapper 重放 284/159 并绑定脚本 SHA；双目标增加 COMDAT；资源原因改为事后无法唯一归因，三项均由原发现方关闭。' \
    '- 交付 D4-G1：首次审查登记有序终端门禁；source commit/tag/push 与候选 manifest 完成后，原发现方终审将 D4-G1 判为 RESOLVED，并规定不再审查、只执行单向机械尾部。'
  printf '\n'
  printf '%s\n' '## 逐字原始附录'
  printf '\n'
  printf '%s\n' '以下 raw 按规格、对抗、交付顺序机械拼接。'
  for raw_file in "${RAW_FILES[@]}"; do
    relative=${raw_file#"$ROOT/"}
    printf '\n\n===== RAW FILE: %s =====\n\n' "$relative"
    awk '{print}' "$raw_file"
  done
} >"$temp_file"

mv -- "$temp_file" "$OUTPUT"
trap - EXIT
printf 'AGGREGATE=%s\n' "$OUTPUT"
printf 'AGGREGATE_SHA256=%s\n' \
  "$(sha256sum "$OUTPUT" | cut -d' ' -f1)"
printf 'RAW_FILE_COUNT=%s\n' "${#RAW_FILES[@]}"
