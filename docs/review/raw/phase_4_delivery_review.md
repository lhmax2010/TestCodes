# Phase 4 独立交付/证据审查

## Prompt

开始 Phase 4 独立交付/证据审查。请只读审查（除了你自己的 raw 审查文件，不得修改产品、测试、其他文档）：检查上传禁区、root git status/.gitignore、GBS/RPM/llvm/gcc/gbs*.conf 是否不会被 stage；patches/Codex-llvm-packaging-phase4.patch 的 clean apply/哈希/嵌套 whitespace 说明；全部 Phase4 原始日志身份；review/manifest/commit/tag/push 尚未完成的顺序要求；docs/dev_memory/phase_4.md 和 mapping 是否准确；此前 remote port22 timeout 的分类不得写成 deploy key 拒绝。此轮 commit/tag/manifest 尚未收口，因此请明确区分当前可修问题与按顺序待完成的终端交付项。把本消息作为 PROMPT 原文、完整未经主代理改写的审查、BLOCKER/MAJOR/MINOR、路径/行号/证据、最终 GO/NO-GO 直接写入 docs/review/raw/phase_4_delivery_review.md。完成后只通知我路径与结论。

补充状态：最新状态已在 `.gitignore` 增加 `/GBS-PHASE4-*/`、`/gbs.conf`、`/gbs_llvm.conf` 和 Phase 3 candidate verify scratch；`phase_4_mechanical_scan_final2.log` 验证 ignore、clean apply 和当前 SHA。以最新状态为准。

## Raw Feedback

### 最终裁决

**NO-GO（仅交付终端门禁尚未闭环）。**

当前审查没有发现 Phase 4 产品、packaging 或已有测试证据中的
BLOCKER/MAJOR；patch、禁传隔离、GBS/RPM 身份、284/284 resident、159/159
diagnostics、文档映射均可进入交付收口。NO-GO 的原因是预期中的 Phase 4
review aggregate、source commit、tag、push 原始证据、terminal manifest、
manifest verify 和 evidence commit 尚不存在，不能在这些终端项完成前宣告
Phase 4 已交付。

### Findings

#### [BLOCKER][D4-G1][终端交付 gate，当前预期未完成] review/commit/tag/push/manifest 链尚未闭环

证据：

- 根仓库当前 HEAD 为
  `b121732 [Phase 3] close review and manifest evidence`，检索不到
  `[Phase 4]` commit。
- `checkpoint/phase_4` 不存在；仅有 Phase 1–3 checkpoint tags。
- `docs/checkpoints.md:9` 仍为 Phase 4“未开始/待定/待建/待重试”。
- `docs/manifests/phase_4_manifest.txt`、Phase 4 manifest verify、Phase 4
  aggregate review 和 Phase 4 push log 均不存在。
- 审查时 index 为空，`git diff --cached --name-only` 为 0；因此也还没有可供
  commit 前终审的 staged whitelist。
- `docs/dev_memory/phase_4.md:3` 和 `:164-166` 准确把当前状态写成实现/本地
  验证完成、等待审查与 Git 收口，并没有提前宣告完成。

这不是要求现在跳过顺序补一个 manifest。精确关闭顺序应为：

1. 完成三路 raw 独立审查；任何 BLOCKER/MAJOR 必须由原发现方复审关闭。
2. 机械生成 review aggregate，并冻结要进入 source commit 的 Phase 4
   产品、测试、patch、日志和文档集合。
3. 只用显式白名单 stage；保存 staging audit，证明
   `GBS-PHASE4-*`、`gbs.conf`、`gbs_llvm.conf`、`llvm/`、`gcc/`、build
   trees、RPM/归档及测试 scratch 的 cached 命中数均为 0。
4. 创建 `[Phase 4]` source commit；创建
   `checkpoint/phase_4` 并让 tag 精确指向该 source commit。
5. 实际尝试 push 分支与 tag，保存完整命令、原始输出和各自 exit code；随后用
   实际 commit/tag/push 结果更新 checkpoints 与 dev_memory。若原始输出仍是
   GitHub SSH `port 22` connection timeout，只能记为
   `[PR_WORKFLOW_ISSUE] SSH port 22 connection timeout`，不得改写成 deploy
   key rejected。历史 Phase 1/2 的 deploy-key 行不是 Phase 4 的证据。
6. 在 raw reviews、aggregate、checkpoint/dev_memory、push log 都稳定后生成
   terminal `phase_4_manifest.txt`，纳入交付 patch SHA、source commit/tag、
   全部终态证据和失败历史身份；manifest 自身及 verify 日志若因自引用排除，
   必须明示。
7. 对 manifest 的全部哈希行实际执行 `sha256sum -c --quiet`，记录 entry、
   missing、failure、exit 和 manifest 自身 SHA；再次执行 cached forbidden
   audit。
8. 用显式白名单创建 `[Phase 4]` evidence commit。此后不得再修改 manifest
   已收录文件，也不得再追加会令 aggregate/manifest 哈希失效的审查内容。

关闭条件：以上八步全部有文件系统证据且最终 verify/cached audit 为 0 后，
D4-G1 才能转为 RESOLVED。当前不要为了消除 `docs/checkpoints.md:9` 的“未开始”
而提前填入尚不存在的 commit/tag/push；它应在第 5 步以真实结果一次性更新。

#### [MAJOR] 无

未发现当前需要修改产品、测试、patch 或既有证据才能关闭的 MAJOR。

#### [MINOR] 无

未发现当前独立于 D4-G1 终端链、需要先行修复的 MINOR。`docs/checkpoints.md:9`
的过渡状态属于 D4-G1 的按序更新项，不另行制造重复 finding。

### 上传禁区与 Git 状态

- `.gitignore:1-3` 根级忽略 `llvm/`、`gcc/`。
- `.gitignore:5-13` 忽略 GBS/build/out，其中
  `.gitignore:10` 的 `/GBS-PHASE4-*/` 命中
  `GBS-PHASE4-Codex/`。
- `.gitignore:15-17` 根级忽略 `gbs.conf`、`gbs_llvm.conf`。
- `.gitignore:19-24` 忽略 RPM 与归档；`:26-38` 忽略对象、库、可执行文件和
  编译 scratch；`:46-47` 忽略已废弃的 Phase 3 candidate verify scratch。
- 独立 `git check-ignore -v` 已确认
  `GBS-PHASE4-Codex/`、`gbs.conf`、`gbs_llvm.conf`、`llvm/`、`gcc/` 命中
  对应规则；`llvm-build/`、`gcc-build/` 和样例 RPM 也命中现有通配规则。
- `git ls-files` 与当前 cached diff 均未命中上述禁传路径或 RPM；当前 index
  本身为空。
- 根 `git status --short` 只显示 `.gitignore` 修改及 Phase 4 文档、日志、
  patch、测试文件为未跟踪；没有显示 GBS 目录、配置、源码树或 RPM。

结论：当前 ignore 边界正确，但 `.gitignore` 自身尚未提交，且 index 尚未生成；
第 3、7 步的 staged whitelist/cached audit 仍是不可省略的终端证据。

### Packaging patch、clean apply 与 whitespace

- `patches/Codex-llvm-packaging-phase4.patch` 当前 SHA-256 为
  `6cc16424e71ffb6e5b383c6bc3df6c639c8a867c611769d9a0b3c3cd2799f7b4`，
  75,626 bytes，只有 3 个 diff：
  `packaging/Codex-clang-phase3.patch`、
  `packaging/clang-c99-inline-fallback-r6-full.patch`、
  `packaging/llvm.spec`。
- `docs/test_logs/phase_4_packaging_clean_apply_final.log:2-5` 记录原始 LLVM
  base `157ff194...` 和 `PACKAGING_CLEAN_APPLY_CHECK=PASS`；`:18-21` 记录
  `llvm.spec` diff check、3 文件状态逐字节比较、文件计数及与当前一致的 SHA。
- 同一日志 `:6-17` 如实保留 41 条 whitespace warning。它们来自外层 patch
  嵌入两个必须逐字节保持的累计 patch 文件，并不等于 `llvm.spec` 自身存在
  whitespace error。`docs/dev_memory/phase_4.md:44-51` 对
  clean-apply、spec-only diff check、嵌套 warning 与不应改动冻结 patch 字节的
  说明准确，没有把 warning 隐藏成无告警。
- `phase_4_packaging_patch_validation.log` 还记录两个 patch asset
  byte-identical、原始→R6→Phase3 apply、19 个最终源码文件 byte compare 和
  MLGO 模型未改；`phase_4_mechanical_scan_final2.log:89-117` 再次把当前
  patch SHA、3 文件、clean apply 与 byte compare 绑定到同一终态。

结论：patch 可交付；不得为了消除外层嵌套 warning 而重写冻结 patch 内容。

### Phase 4 原始日志身份

日志身份和历史/终态关系一致：

- GBS：三个 `phase_4_gbs_export_*.log` 是 armv7l/aarch64/x86_64
  export-only 预检；`phase_4_gbs_x86_64_build.log:17051-17066` 是唯一正式
  x86_64 host RPM 构建，成功包数 1、exit 0。构建日志 1,853,441 bytes，
  不是空摘要。
- RPM：`phase_4_gbs_x86_64_rpm_sha256.log` 有 23 条 hash、23 个唯一
  路径；对应 22 binary RPM + 1 SRPM。RPM 文件本身留在 ignore 范围，不应
  上传。
- runtime/help/target：
  `phase_4_rpm_runtime_dependencies.log` 是补齐同一 GBS cache 中
  `libxml2.so.16` 后的终态依赖日志；`phase_4_rpm_help_and_dual_target.log:2-13`
  绑定 RPM Clang SHA，driver/cc1 help 均 PASS，ARMv7/AArch64 对象与 weak
  hidden fallback 符号均 PASS。
- resident：`phase_4_rpm_resident_final_console.log:1` 保存 RPM wrapper 和
  RPM LLVM tools 的完整命令，`:2-17` 为 13 表共 284 行、failed=0、exit 0；
  独立汇总 CSV 实得 284 数据行且没有 `,fail,`。
- diagnostics：`phase_4_rpm_diagnostics_final/summary.txt:1-3` 是必须保留的
  首轮 155/159、fail=4 包装器失败历史；
  `phase_4_rpm_diagnostics_final2/summary.txt:1-3` 才是修复 direct-cc1
  resource-dir 传参后的终态 159/159、fail=0。文档没有覆盖或冒充首轮。
- mechanical：`phase_4_mechanical_scan_initial.log` 是扫描器自身 3 failures
  的历史；`phase_4_mechanical_scan_final.log` 是扩展 delivery checks 前的
  首次 0 failures；最新终态
  `phase_4_mechanical_scan_final2.log:89-142,365-379` 增加当前 patch、
  clean apply、ignore、失败历史与 wrapper 形状核对，最终
  `TOTAL_FAILURES=0`。`docs/dev_memory/phase_4.md:120-129` 与
  `docs/phase_4_spec_test_mapping.md:20` 都已准确指向 `final2`。
- resource：
  `phase_4_resource_control_after_user_interrupt.log:3-15` 记录可用内存约
  19 GiB、build process count 0、连续采样无持续 swap-in/out，以及后续
  serial/最多 2 workers 的约束。审查时再次确认没有
  gbs/ninja/cmake/clang/make 构建进程；本审查没有重跑任何构建或测试。

### 文档与架构判据

- `docs/dev_memory/phase_4.md:9-22` 按冻结 operation package 正确解释：交付物
  是一次 x86_64 host LLVM RPM，内含 ARM/AArch64 backends；双架构出口通过
  RPM Clang 实际生成 ARMv7/AArch64 对象验证，不是再构建两套 native LLVM
  RPM。
- `docs/dev_memory/phase_4.md:24-129` 对三文件 packaging、patch SHA、
  GBS/RPM 数量、runtime、284 resident、159 diagnostics、失败历史和 final2
  机械扫描的描述均与原始日志一致。
- `docs/phase_4_spec_test_mapping.md:6-20` 的 PR-4 要求、证据路径和结果与现有
  日志一致；`:22-32` 的架构判据与冻结操作包一致。
- `docs/dev_memory/phase_4.md:162-166` 正确将未来 SSH timeout 归入
  `[PR_WORKFLOW_ISSUE]`，且没有把尚未发生的 Phase 4 push 写成 deploy-key
  拒绝。

### 复审结论

Phase 4 的实现/测试/证据准备状态为 **GO for delivery closeout**；Phase 4
整体交付状态仍为 **NO-GO**，唯一阻塞项是 D4-G1 的有序终端链。完成 D4-G1
后，如 manifest verify、cached forbidden audit 均为 0，且没有再修改已收录
文件，本交付审查可转 GO；若期间出现新的 BLOCKER/MAJOR，必须回到原发现方
复审，不能由 aggregate 代替裁决。
