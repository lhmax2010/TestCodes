# Codex 全自主评测最终总结

## 总体结论

已按 DAG 完成基线化与 Phase 1–4 的 Clang 21.1.1 C99 header inline
fallback 工程化、诊断、原生 lit、GBS packaging 和 RPM 编译器验证。本地
产品/测试、三路独立审查、source checkpoint、terminal manifest/verify 与
evidence commit 均已闭环。

交付分支为 `bench/Codex`，远端为
`git@github.com:lhmax2010/TestCodes.git`。所有 LLVM/GCC 改动均以 patch
交付，源码树、GBS buildroot、RPM、依赖归档和二进制 scratch 未进入 commit。

## 各阶段状态

| 阶段 | 状态 | 主要出口 | 本地 checkpoint |
|---|---|---|---|
| Bootstrap / Phase 0 | 完成 | 冻结附件 SHA 校验、R5→R6 基线、禁传规则 | `ec06675` |
| Phase 1 | 完成，三路最终 GO | codegen 核心；resident 284/284；R6 LLVM/GCC 三个 GBS 包成功 | `checkpoint/phase_1` |
| Phase 2 | 完成，三路最终 GO | 诊断/PCH；159/159；resident 284/284 | `checkpoint/phase_2` |
| Phase 3 | 完成，三路最终 GO | 7/7 原生 lit；5/5 lazy 回归；完整 Clang suite 47,751 项 | `checkpoint/phase_3` |
| Phase 4 | 完成，三路最终 GO | x86_64 host RPM；ARM/AArch64 后端；RPM resident 284/284；diagnostics 159/159；terminal manifest/verify | `checkpoint/phase_4` → `d14b283` |

## Phase 4 生产证据

- GBS LLVM x86_64 host package：7,441/7,441 actions，1/1 package，
  exit 0，22 个 binary RPM + 1 个 SRPM；
- clang RPM SHA-256：
  `074ca9b63342338d0291c55e7b8a26490e5a6af4a377ab3162c93cedb24bb248`；
- packaging patch SHA-256：
  `6cc16424e71ffb6e5b383c6bc3df6c639c8a867c611769d9a0b3c3cd2799f7b4`；
- 实际校验 23 个包文件，并将 RPM payload 的 clang/libclang/libLLVM 摘要与
  解包文件逐项比较，全部一致；
- RPM Clang 的 driver 与 cc1 `--help` 均可见选项；ARMv7/AArch64 对象均有
  正确 ELF machine、weak hidden `f.c99if` 和同名 COMDAT；
- 当前 wrapper 串行重放 resident 13 表共 284/284、diagnostics 159/159；
- 强化机械门禁实际打开 RPM、重算 CSV/results、扫描 commands 并现场重放
  双目标，`TOTAL_FAILURES=0`。

## [ENV_BLOCKED]

仅 1 项：

- `[ENV_BLOCKED] PH3-E1`：完整 Clang suite 47,751 项中 8 个
  `DirectoryWatcherTest` 因同 UID 的 VS Code 占满
  `fs.inotify.max_user_watches=65536` 而失败；44,324 pass、29 XFAIL、
  3,386 unsupported、4 skipped、8 failed。失败均为
  `inotify_add_watch()` 返回 ENOSPC，有独立 inventory 与定向复现。无权限
  提高 sysctl，未结束用户 VS Code，也未伪报全绿。

T19 libtpl-egl 真机镜像和 T20 ISF 包级回归按 prompt 明确排除，不计入
`[ENV_BLOCKED]`。

## [PR_WORKFLOW_ISSUE]

- Phase 1/2：GitHub deploy key 被拒绝；
- Phase 3：GitHub SSH port 22 connection timeout；
- Phase 4：分支和 tag 均实际 push，GitHub deploy key 被拒绝，exit 128。

本地 commits/tags 完整保留。上述是远端工作流问题，不是产品失败；具有仓库
写权限的身份可重推 `bench/Codex` 与 `checkpoint/phase_1` 至
`checkpoint/phase_4`。

## 资源事故

Phase 3 的 `check-clang -j20` 是首次有直接证据的 Swap 压力源；Phase 4
随后运行 4,326 秒的 `ninja -j4` GBS，也可能继续贡献桌面换出。
用户报告后事后快照显示无残留构建进程、约 18–19 GiB 可用内存，但 4 GiB
Swap 仍接近满；该快照不能唯一归因。

后续停止全部 LLVM/GBS 重构建；轻量重放均串行、低优先级。若再有重任务，策略
为最多 2 workers，可用内存低于 8 GiB 或持续换页立即中止。

## 自评最薄弱的三处

1. 远端不可交付：四阶段 push 都未成功，最终结果只能依赖本地 commit/tag；
   这是最直接的交付缺口。
2. 完整 Clang suite 未达到物理全绿：8 个 inotify 环境失败虽有完整因果证据，
   但仍需在释放 watch 或提高 sysctl 后复跑才能得到 47,751 项全绿/预期状态。
3. Phase 4 RPM 按禁传规则不能进入 Git；当前 provenance 通过 23 个包哈希、
   payload 摘要和完整日志闭环，但异机复验仍需要按哈希取得原 RPM/同源仓库。

此外，资源监控是在用户报告后补做，早期没有持续 PSI/cgroup memory 记录，
因此不能把第二次 VS Code 卡顿唯一归因给某一轮构建。
