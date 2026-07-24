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

---

## D4-G1 原发现方终审 Prompt

补强更新：新增双目标/help 永久 runner 和含6条命令的 final2 日志；机械扫描终态现为 phase_4_mechanical_scan_final3.log。请使用最新状态。

请作为 D4-G1 原发现方执行 Phase 4 交付终审，只读，除把本轮完整 prompt+原始反馈追加到 docs/review/raw/phase_4_delivery_review.md 外不得修改其他文件，不跑重任务。请逐项检查：source commit d14b283f6a1a966995989753258ee4f91d2304d9，message `[Phase 4] integrate GBS RPM packaging and verification`；checkpoint/phase_4 精确指向它；phase_4_staging_audit.log 2832 files 且 forbidden/outside/source/GBS/RPM/binary/direct-packaging 全0，commit tree forbidden0；phase_4_source_commit.log；phase_4_push.log 分支/tag exit128 且本次真实原因为 deploy key denied（不要与Phase3 port22 timeout混淆）；checkpoints/dev_memory/FINAL_SUMMARY 当前文字；packaging patch SHA/clean apply；spec/adversarial raw 最终都0/0/0 GO；aggregate 已机械拼接；candidate phase_4_manifest.txt 为17035 hashes、duplicate0/forbidden0，phase_4_manifest_verify_candidate.log 当前 exit0/missing0/failure0（首轮临时文件missing失败已修复并覆盖摘要，但生成器源码有排除规则）。请核对 manifest 范围和关键文件hash。由于你本轮必须追加 raw，candidate manifest/aggregate 将必然过时：若无其他问题，请明确给出终端单向闭环裁决（追加本raw→机械重建aggregate→将docs状态改最终→重生terminal manifest→final sha256sum -c→cached forbidden audit→evidence commit，之后不再审查），并逐项裁定 D4-G1 RESOLVED/OPEN 与最终 GO/NO-GO。若发现新 BLOCKER/MAJOR请给路径和精确关闭条件。

## D4-G1 原发现方终审 Raw Feedback

# Phase 4 交付终审报告

终审结论：**产品、测试、packaging、review 与 Git source checkpoint 实质门禁
GO；D4-G1 RESOLVED（仅余本轮强制追加 raw 后的终端机械收口）。当前文件系统
暂为 NO-GO，严格完成本文规定的单向七步后自动转最终 GO，无需也不得再发起一轮
审查。**

未发现新的产品或证据 BLOCKER/MAJOR/MINOR。

## D4-G1 逐项裁定

| D4-G1 子项 | 终审状态 | 文件系统依据 |
|---|---|---|
| 三路独立审查与原发现方闭环 | **RESOLVED** | `docs/review/raw/phase_4_spec_review.md` 最后一轮为 BLOCKER/MAJOR/MINOR `0/0/0`、GO；`phase_4_adversarial_review.md` 将 P4-A1–A4 全部判为 RESOLVED，终态 `0/0/0`、GO。本报告是交付原发现方终审。 |
| source staging 白名单与禁传审计 | **RESOLVED** | `docs/test_logs/phase_4_staging_audit.log:2-12` 记录 staged 2,832、forbidden/outside/source/GBS config or root/RPM archive/binary scratch/direct LLVM packaging 全 0、whitelist exit 0；patch SHA 为当前 `6cc164...f7b4`。`phase_4_source_commit.log:5-7` 另记录 commit file count 2,832、commit forbidden 0、tag exit 0。 |
| source commit 与 checkpoint tag | **RESOLVED** | 当前 HEAD 为 `d14b283f6a1a966995989753258ee4f91d2304d9`，subject 精确为 `[Phase 4] integrate GBS RPM packaging and verification`，parent 为 Phase 3 evidence commit `b121732...`；`checkpoint/phase_4^{commit}` 精确解析到同一 SHA。 |
| 分支/tag push 尝试与环境分类 | **RESOLVED（远端结果为 PR_WORKFLOW_ISSUE）** | `phase_4_push.log:3-16` 保存分支与 tag 的完整命令、两次原始 `Permission ... denied to deploy key`、两次 exit 128；`:17` 分类为 `[PR_WORKFLOW_ISSUE]`。这是本次 Phase 4 的真实错误，不是 Phase 3 的 SSH port 22 timeout。 |
| checkpoints/dev_memory/FINAL_SUMMARY 过渡状态 | **RESOLVED，终态措辞按下述单向步骤更新** | `docs/checkpoints.md:9`、`docs/dev_memory/phase_4.md:217-231` 和 `docs/FINAL_SUMMARY.md:3-12,16-22,54-62` 均准确写明 source/tag 已完成、Phase 4 deploy-key denied、terminal manifest/evidence 正在收口；没有提前虚构 evidence commit。Final Summary 还在 `:64-84` 如实披露资源归因限制和三处薄弱点。 |
| packaging patch 身份与 clean apply | **RESOLVED** | 当前 `patches/Codex-llvm-packaging-phase4.patch` SHA-256 仍为 `6cc16424e71ffb6e5b383c6bc3df6c639c8a867c611769d9a0b3c3cd2799f7b4`；`phase_4_packaging_clean_apply_final.log:5,18-21` 仍为 apply PASS、spec diff check PASS、3 文件 byte compare PASS、相同 SHA。嵌套 patch 的 41 条 whitespace warning 已在 dev_memory 准确披露，不应改写冻结字节。 |
| review aggregate | **RESOLVED（本轮追加后按设计重建一次）** | `tests/phase4/build_phase4_review_aggregate.sh:6-16,24-54` 固定规格→对抗→交付三路顺序并机械 `awk` 拼接 raw；当前 `phase_4_review_aggregate_build.log` SHA 与当前 aggregate 一致，raw file count 3。本轮追加会使旧 aggregate 预期过时，不构成新 finding。 |
| candidate manifest 与 verify | **RESOLVED（候选有效；本轮追加后必须生成 terminal）** | 当前 manifest 有 17,035 条 SHA、重复路径 0、禁传路径 0；`phase_4_manifest_verify_candidate.log:2-7` 记录 manifest SHA、entry 17,035、exit 0、missing 0、failure 0、耗时 1 秒。本轮追加 raw 后，其 raw/aggregate 哈希必然失效，故它只作为已验证 candidate，不能冒充 terminal。 |

**D4-G1 总体状态：RESOLVED（仅余本报告触发的、不可在审查前完成的终端机械
尾部）。** source commit/tag/push/staging 等实质关闭条件已经满足；余下动作不含
新的判断或产品变更，按下文固定顺序执行即可。

## Source commit、tag 与禁传边界复核

- 独立读取 Git 对象确认 source commit SHA、parent、subject 与 tree 均稳定；
  `checkpoint/phase_4` 指向该 commit。
- source commit 全树共有 17,031 个文件；这是历史交付树总量，不应与
  `phase_4_staging_audit.log` 中 Phase 4 source commit 的 2,832 个变更文件数
  混淆。独立扫描 commit tree 未命中根 `llvm/`、`gcc/`、`GBS-PHASE4-*`、
  `gbs.conf`、`gbs_llvm.conf`、buildroot、RPM 或二进制 scratch。
- 当前 index 为空；工作区只有终端交付用的 checkpoints/dev_memory 修改以及
  FINAL_SUMMARY、manifest、candidate verify、push/source commit 日志和
  manifest generator。未出现源码树、GBS root、RPM 或 binary payload。
- `.gitignore` 已在 source commit 中固化 `/llvm/`、`/gcc/`、
  `/GBS-PHASE4-*/`、`/gbs.conf`、`/gbs_llvm.conf`、RPM/archive 与编译
  scratch 规则。

结论：source commit 的上传禁区与 staging 白名单门禁关闭。evidence commit
前仍必须对最终 cached 集合再做一次 forbidden audit；不能仅复用 source
commit 的审计结果。

## Push 原因分类复核

Phase 4 原始 stderr 是：

```text
ERROR: Permission to lhmax2010/TestCodes.git denied to deploy key
```

分支和 tag 各出现一次，均 exit 128。`docs/checkpoints.md:9`、
`docs/dev_memory/phase_4.md:226-229`、`docs/FINAL_SUMMARY.md:56-58` 与
candidate manifest 的分类全部一致。Phase 3 的原始失败是 GitHub SSH port 22
connection timeout；当前文档明确并列二者，没有把 Phase 4 错写成 timeout，
也没有把 Phase 3 改写成 deploy-key denied。

## 终态测试/review 身份复核

早期 `phase_4_mechanical_scan_final3.log` 和
`phase_4_rpm_help_and_dual_target_final2.log` 已被后续对抗整改证据超越；
当前终态应认：

- `phase_4_rpm_provenance_review_fix.log`：23 个现场 RPM/SRPM hash 与三项
  RPM payload→extracted 文件 compare 全 PASS，exit 0；
- `phase_4_rpm_help_and_dual_target_review_fix.log`：driver/cc1 help、
  ARM/AArch64 Machine、WEAK/HIDDEN 与 COMDAT，保存 8 条命令；
- `phase_4_rpm_resident_review_fix_console.log`：当前 wrapper 串行重放
  284/284、exit 0，并绑定 RPM/wrapper/runner；
- `phase_4_rpm_diagnostics_review_fix_console.log`：159/159、failed 0；
- `phase_4_mechanical_scan_review_fix2.log`：实际调用 provenance 与双目标
  runner、结构化重算 resident/diagnostics，并在 `:670` 给出
  `TOTAL_FAILURES=0`。

规格和对抗原发现方已在各自 raw 最后一轮逐项复核上述整改并给出
BLOCKER/MAJOR/MINOR `0/0/0`、GO。aggregate 的前部仍包含首审 NO-GO 是保留
历史，不是当前裁决；其说明明确要求以每路 raw 最后一轮为准。

## Candidate manifest 范围与关键哈希

当前 `docs/manifests/phase_4_manifest.txt`：

- header 明列生成模式 `candidate`、source commit/tag、Phase 4 deploy-key
  denied、patch SHA，并明确排除 manifest 自身与 candidate/final verify；
- 有 17,035 条 hash，`DUPLICATE_PATH_COUNT=0`、
  `FORBIDDEN_PATH_COUNT=0`；独立重算路径数与禁传表达式结果一致；
- 17,031 条来自 source commit 全树；另外纳入当前未提交的
  `docs/FINAL_SUMMARY.md`、`phase_4_push.log`、
  `phase_4_source_commit.log`、`tests/phase4/build_phase4_manifest.sh`，
  合计 17,035。checkpoints/dev_memory 是对已跟踪路径的更新，不增加路径数；
- 抽查以下关键条目均为当前字节 MATCH：
  packaging patch、clean-apply、mechanical review-fix2、RPM provenance、
  resident/diagnostics/help review-fix、三路 raw、aggregate、push、
  staging/source-commit 日志、checkpoints、dev_memory、FINAL_SUMMARY 和
  manifest generator；
- packaging patch 条目精确为
  `6cc16424e71ffb6e5b383c6bc3df6c639c8a867c611769d9a0b3c3cd2799f7b4`；
  当前 candidate manifest SHA 为
  `cdfec812ce9f63606cb212e218dcc3b34cf64fb822788b91d18db9073b2fc2b9`。

候选验证首轮曾因生成期间的临时 `.phase_4_manifest.*` 被枚举、随后移动而产生
missing；该失败摘要被后续成功候选运行覆盖，没有独立失败日志可供复核。此事由
本轮 prompt 与本 raw 明确保留。它是 candidate 生成器的临时文件枚举问题，不是
产品、RPM 或当前 manifest 哈希失败：

- generator `tests/phase4/build_phase4_manifest.sh:18-24` 使用受 trap 管理的
  临时文件；
- `:30-35` 现已显式排除 manifest 自身、`.phase_4_manifest.*` 和所有
  `phase_4_manifest_verify_*`；
- 当前 candidate verify 为 exit 0、missing 0、failure 0，且生成器源码本身
  已进入 manifest。

因此不新增 open MINOR；但 terminal verify 必须写入新的 final 日志，不得覆盖
candidate 日志，也不得再覆盖任何失败结果。若 terminal 仍出现 missing/failure，
必须停止且保持 NO-GO。

## 严重级别

- BLOCKER：0；原 D4-G1 实质条件已关闭。
- MAJOR：0。
- MINOR：0。

没有新的代码或证据修复项。余下仅是由“审查必须追加到被 manifest 收录的 raw”
产生的有向自引用收口，不能通过继续召回 reviewer 解决。

## 精确终端单向闭环裁决

本报告追加后，三路 raw 立即冻结；之后不再追加任何审查。主代理严格按以下顺序
执行：

1. **追加本 raw**：即本报告；完成后冻结三路 raw。
2. **机械重建 aggregate**：运行固定 builder，从冻结三路 raw 重建
   `docs/review/phase_4_review_result.md`，保存新的 aggregate SHA，不人工改写
   raw 附录。
3. **将 docs 状态改为最终**：把 `docs/checkpoints.md`、
   `docs/dev_memory/phase_4.md` 和 `docs/FINAL_SUMMARY.md` 从“交付收口中”
   改为“三路最终 GO/本地 Phase 4 完成”，继续如实写明远端 deploy-key denied
   与 evidence commit 的本地性质；不得把 Phase 3 timeout 与 Phase 4
   deploy-key failure 互换。
4. **重生 terminal manifest**：以 `terminal` 模式生成，纳入本轮 raw、新
   aggregate 和最终 docs 的 SHA；保留 source commit/tag、patch SHA、17,035
   候选范围基线、禁传 0，以及 manifest/verify 自引用排除说明。
5. **final `sha256sum -c`**：对 terminal manifest 的每一条 hash 实际校验，
   新建并保留 final verify 日志；必须 exit 0、missing 0、failure 0，entry
   count 与 terminal manifest header 一致。不得覆盖 candidate verify。
6. **cached forbidden audit**：只以显式白名单 stage terminal evidence；
   对最终 index 验证 outside/source/GBS/config/RPM/archive/binary/direct
   packaging 全 0。若任一非零，停止且保持 NO-GO。
7. **evidence commit**：创建 `[Phase 4]` evidence commit；确认 source
   checkpoint tag 仍指向 `d14b283...`，工作树没有未提交的 Phase 4 交付文件。
   此后不得修改 manifest 已收录文件、不得追加审查，也不得为“再确认”重启
   自引用循环。

若第 4–6 步出现 manifest hash mismatch、missing、failure、重复/禁传路径或
cached forbidden 命中，则本裁决自动退回 NO-GO；必须修复机械问题，但若涉及
产品或新的 BLOCKER/MAJOR 才重新召回原发现方。

## 最终裁定

**D4-G1：RESOLVED（仅余上述强制终端机械尾部）。**

**最终裁定：条件 GO / 当前文件系统 NO-GO。** 完成七步且所有终态计数为 0
后，Phase 4 自动转为最终 GO；无需再次审查。当前不能把 candidate manifest
或尚未创建的 evidence commit 写成已经完成。
