# 设计冲突记录（只记录，不提案不等待）

## C-1 实现基线版本：R7/R7b vs R6（2026-07-27，Phase 0）

- 冲突双方：
  - `docs/design.md` §2.3："基线代码 = R7 full patch（r5-full + r5-to-r6 + r6-to-r7 叠加）"；
    `docs/llvm_optimize_docs/../README.md`（封包说明）同称 "current baseline is R7b"。
  - 评测 prompt 第 0 步："依序应用 r5-full → r5-to-r6（每步先 git apply --check），得到 R6 基线后再开始 Phase 开发"。
- 处置：服从评测 prompt（任务直接指令，且其评测模式改写条款声明覆盖冲突条款）。R6 基线已按指令落树。
- 影响：Phase 1–2 须自行完成 R6→R7 级缺陷修复（spec 正文已将该批修复的语义钉死）+ M1 新增面。design.md §7 Phase 1 目标描述（"R6 patch 的 codegen 路径工程化"）与该处置自洽。

## C-2 工单基线声明（2026-07-27，Phase 0）

- 冲突双方：附件B（m1-workorder-v2）头部"基线代码 = R7b full patch" vs 评测 prompt 的 R6 基线指定。
- 处置：同 C-1，服从 prompt。工单 PR 范围与出口判据本身与 spec 无冲突，照用。

（后续 Phase 发现的冲突按时间序追加）

## C-3 R2 GNU89 note vs TableGen 约束（2026-08-04，Phase 1 修复）

- 冲突双方：
  - 附件A spec §3.2 / PR-1 R2：`-std=gnu89`/`-fgnu89-inline` 时 flag no-op，"TU 内确有候选时一条 note"。
  - Clang TableGen 实现：`Note` 诊断不能加入 `InGroup`（`clang-tblgen` 断言 `Note can't be in a DiagGroup`）；plain Note 在 standalone 无父诊断时不被输出。
- 处置：将 `note_c99_inline_fallback_gnu89` 改为 `Warning` 并加入 `C99InlineFallback` 组 + `DefaultIgnore`，消息文本不变。`-Wc99-inline-fallback` 开启时受控输出，语义等效。
- 影响：诊断类别从 Note 降级为 Warning；测试 runner 按消息文本计数，断言通过。`docs/dev_memory/phase_1_codegen.md` D1-6 记录 rationale。
