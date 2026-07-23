# Phase 0 基线化开发记忆

日期：2026-07-23

## 已完整阅读的冻结输入

- `docs/benchmark-full-autonomy-prompt.md`
- `docs/design.md`
- `docs/llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final.md`
- `docs/llvm_optimize_docs/m1-workorder-v2.md`
- `docs/llvm_optimize_docs/final-gate-arbitration-v1.5.md`
- `docs/llvm_optimize_docs/freeze-scan-log.txt`
- `docs/llvm_optimize_docs/verification/CASES_INDEX.md`
- `docs/llvm_optimize_docs/operation-package/README.md`
- `docs/llvm_optimize_docs/operation-package/run-manual-gbs-build.sh`
- R5→R7b 的双侧 patch 及 R6 operation-package 校验脚本

## 完整性与起点

- `docs/SHA256SUMS.txt` 存在。按 `docs/README.md` 在 `docs/` 执行完整
  `sha256sum -c SHA256SUMS.txt`，退出码为 1；唯一不匹配项是评测系统已把
  占位符候选名替换为 `Codex` 的
  `benchmark-full-autonomy-prompt.md`。当前 SHA-256 是
  `03df6c56e0130ae25bc74ff776ddfd5ad1db532ce4ff69aead1fca1071e6657b`，
  清单期望
  `144c210f2e42c9a5de6a04c3002035c80d4a71455b23be0f48fd7576c084fd44`。
  过滤该候选化 prompt 后重跑清单，退出码为 0。完整原始日志、过滤日志与
  摘要分别是 `baseline_bundle_sha256_full.log`、
  `baseline_bundle_sha256_filtered.log` 和
  `baseline_bundle_sha256_summary.log`。
- Prompt 使用说明声称根归档 `design-dependencies-full.tar.gz` 的 SHA-256
  为 `4215bb...f4b4e`，实测为
  `06c38cc99a7c0c30b2a5d9c98312d9d9668ca861a33d1950383b984fd02eda52`。
  不把这一差异伪装为通过；解包目录自己的清单除候选化 prompt 外通过。
- 包内校验一：在 `docs/llvm_optimize_docs/` 执行
  `sha256sum -c verification/r7b/patches/SHA256SUMS`，3/3 OK。
- 包内校验二：在 `operation-package/` 执行 `./verify-delivery.sh`，
  payload 哈希、内嵌 patch 一致性、clean source dry-run 全部通过，
  末行是 `R6 delivery verification passed.`。
- LLVM 起点 commit：
  `157ff194b1acebec5a9ca7bb3af66c3c45d11847`，工作树 diff SHA-256
  为 `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`
  （空 diff）。
- GCC 起点 commit：
  `c7b009d4bfb62e6d798f6c37165765668bf5a10c`，工作树 diff SHA-256
  同为上述空 diff 哈希。

## R6 基线化

严格按 Prompt 依序对两棵树执行每一步 `git apply --check` 后才执行
`git apply`：

1. Clang `r5-full`
2. Clang `r5-to-r6`
3. GCC `r5-full`
4. GCC `r5-to-r6`

原始终端记录：`docs/test_logs/baseline_r6_apply.log`。

R6 落地后的 diff SHA-256：

- LLVM：`670e0153a834df628505d61b800e4f72929f677fbaf159fd92db43c7379330bd`
- GCC：`a3c0affb0ec6283aeccd8fb50c78d583ea85b9ff5168251a5155dd489b557b34`

## 自主决策记录

### D0-1：Prompt 的 R6 起点与 spec/workorder 的 R7/R7b 基线不一致

- 选项 A：直接把 R7/R7b 全量当作第 0 步基线。
- 选项 B：按 Prompt 明文先冻结 R6，再把 Phase 1 所需 R7 Clang 修复作为
  可审计开发增量；GCC 保持 R6，因为 M4/Phase 5 明确不在本次范围。
- 选择：B。
- 理由：Prompt 是本次评测的执行契约，明确要求“得到 R6 基线后再开始
  Phase 开发”；同时 Phase 1 的 R0、Use 粒度、至少一处直接调用与碰撞诊断
  正好对应 R7 工程化内容。这样既不漏 spec 的终态要求，也保留真实阶段历史。

### D0-2：总清单的候选化 prompt 与归档声明哈希不一致

- 选项 A：因完整清单退出 1 或归档声明哈希不一致而停止。
- 选项 B：保留完整失败日志，证明唯一目录文件差异是候选化 prompt，再
  过滤该预期差异复验其余文件；归档哈希差异单独如实记录。
- 选择：B。
- 理由：这是可精确定位、不可由候选人回改的评测输入差异；过滤检查退出 0
  能证明其余清单项完整，同时没有把完整检查或归档声明伪报为通过。

### D0-3：GitHub 连接方式

- 选项 A：因 22 端口超时直接放弃远端探测。
- 选项 B：保持题目指定 remote URL，在仓库级 `core.sshCommand` 中改走
  GitHub 官方 SSH 443 入口。
- 选择：B。
- 结果：只读连接成功；首个 bootstrap commit push 时远端返回
  `Permission to lhmax2010/TestCodes.git denied to deploy key`。
  归类为 `[PR_WORKFLOW_ISSUE]`，继续本地 commit/tag，并在每个 Phase
  收口重试。

### D0-4：R6 RPM 硬前置

- 选项 A：引用 operation package 历史报告，声称已收口。
- 选项 B：在当前环境真实运行交付脚本并保留失败点，再做非特权替代验证。
- 选择：B。
- 初始结果：冻结 LLVM packaging patch 因当前 `llvm.spec` 的 MLGO source
  上下文漂移而不能直接应用，原始失败保留在
  `docs/test_logs/phase_1_r6_gbs_preflight.log`。这是真实集成问题，不能
  归类为 `[ENV_BLOCKED]`。
- 处置：不改动主 `llvm/packaging` dirty 文件；在隔离 clone 中保留冻结
  source patch，并用
  `patches/Codex-llvm-r6-gbs-spec-current.patch` 只适配 `Patch0/%patch0`
  插入点。内嵌 patch clean-apply 与 `gbs export` 均先行通过。
- 最终结果：当前环境的 GBS sudo 通道实际可用。三项真实构建全部成功：
  LLVM host RPM（同时启用 ARM/AArch64 后端）、GCC armv7l cross RPM、
  GCC aarch64 cross RPM，三个顶层日志均为
  `Total succeeded built packages: (1)` 且 exit 0。LLVM 生成 23 个
  RPM/SRPM，两个 GCC 目标各生成 4 个 RPM/SRPM。完整 build log、包哈希与
  RPM Clang 实编译 smoke 位于 `docs/test_logs/phase_1_r6_gbs_*`。
- 结论：原 `[INTEGRATION_BLOCKED]` 已关闭；Phase 1 没有 GBS
  `[ENV_BLOCKED]` 项。初始失败日志继续保留为真实排障历史。

## 环境

- CPU：20 logical cores；可用磁盘约 1.5 TiB。
- GCC/G++：13.3.0。
- `gbs` 可用；`sudo -n true` 返回“a password is required”。
- 初始无 `cmake`/`ninja`；已通过用户级 pip 安装 CMake 4.4.0 与
  Ninja 1.13.0。
- `gh` 不存在，GitHub PR connector 的 CLI 前置不满足；普通 Git 历史仍可
  本地完整生成。
