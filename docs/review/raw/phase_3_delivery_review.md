# Phase 3 独立交付/证据审查

## Prompt

```text
你是 Phase 3 独立交付/证据审查代理。只做审查，不得修改 llvm/、tests/、patches/ 或交付源码；唯一允许写入的文件是 `docs/review/raw/phase_3_delivery_review.md`。请完整阅读 `docs/benchmark-full-autonomy-prompt.md` 的 R13/P1/R3/隔离与提交纪律，以及 design/工单 Phase 3 条款；审查根仓库状态、.gitignore、禁传项、Phase 3 所有原始日志、diagnostics 159、resident 284、机械扫描、全量 suite 环境分类、累计 patch SHA 与 R6 clean-apply/18 文件 cmp、dev_memory。特别检查是否有陈旧/自相矛盾证据、未跟踪关键文件、manifest/commit/tag/push 尚未闭环，以及 gbs.conf/gbs_llvm.conf、llvm/gcc/build 目录是否会误入提交。按 BLOCKER/MAJOR/MINOR/NIT 分级，给出当前 GO/NO-GO 和精确关闭条件；预期尚未完成的 manifest/commit/tag 也必须作为交付 gate 明确列出，不能替主代理提前宣告通过。你必须用 apply_patch 自己创建 `docs/review/raw/phase_3_delivery_review.md`，文件中先原样保存本条完整 prompt（`## Prompt`），再写未改写原始反馈（`## Raw Feedback`）。最终聊天回复应与 Raw Feedback 一致。只认文件系统和命令证据。
```

## Raw Feedback

# Phase 3 独立交付/证据审查报告

审查结论：**NO-GO**。当前产品测试主体有充分实跑证据，但 Phase 3 尚未形成
可由 Git checkpoint 还原的终态交付；另有 2 项机械/补丁证据 MAJOR 和 1 项
禁传 staging MAJOR。当前共 1 项 BLOCKER、3 项 MAJOR、2 项 MINOR。以下结论
只基于审查时文件系统；主代理在审查期间新增的两处纯 `clang-format` 调整已
纳入“patch/tree 瞬时不一致”判断。

## [BLOCKER] D3-G1：P1/R3/Git checkpoint 与 review 交付链尚未建立

文件系统实况：

- 根仓库 HEAD 仍为 Phase 2 evidence commit
  `b6e06d82dfb9f3d509c0d86d82940f856b685811`；历史中没有 `[Phase 3]`
  commit。
- 只有 `checkpoint/phase_1`、`checkpoint/phase_2`，没有
  `checkpoint/phase_3`。
- `docs/checkpoints.md` 仍把 Phase 3 标为“未开始”。
- `docs/manifests/phase_3_manifest.txt`、Phase 3 manifest verify 日志、
  `docs/review/phase_3_review_result.md`、Phase 3 push 原始日志均不存在。
- Phase 3 patch、dev_memory、测试日志和机械扫描脚本修改均未跟踪；审查时
  index 为空。这不是证据丢失，但说明当前不存在可复现 checkpoint。
- 远端配置为要求的 `git@github.com:lhmax2010/TestCodes.git`，但 Phase 2
  的 push 失败不能替代 Phase 3 的分支/tag 实际重试与原始输出。

这直接违反硬门禁 P1（终态 manifest）和 R3（代码、UT 报告、dev_memory、
checkpoint tag、review 记录五件齐全），也未满足每 Phase `[Phase N]`
commit、tag、push 的提交纪律。

精确关闭条件：

1. 先关闭本报告及其他 Phase 3 reviewer 的所有 BLOCKER/MAJOR，并把每路
   prompt、原始反馈、处置和复审逐字聚合到
   `docs/review/phase_3_review_result.md`。
2. 完成下述 patch/机械扫描修复后，以明确白名单创建至少一个
   `[Phase 3]` source commit，创建 `checkpoint/phase_3`，更新
   `docs/checkpoints.md`。
3. 实际 push `bench/Codex` 与 `checkpoint/phase_3`；无论成功或因 deploy
   key 失败，都保存命令、原始输出、两个退出码和
   `[PR_WORKFLOW_ISSUE]` 分类。
4. 在 review、patch、push 日志、checkpoint/dev_memory 都稳定后生成
   `docs/manifests/phase_3_manifest.txt`：列出最终 patch SHA、source
   commit、tag、全部交付文件 SHA-256、实际测试命令与终态/历史日志身份。
   manifest 自身及 verify 日志若因自引用排除，必须明示。对全部哈希行实际
   执行 `sha256sum -c`，结果必须 missing=0、failure=0、exit=0；最后提交
   `[Phase 3]` evidence commit。终端 manifest 之后不得再修改其已收录文件。

## [MAJOR] D3-M1：当前累计 patch 与 clean-apply/18 cmp 已被后续源码调整淘汰

既有快照本身曾通过：

- `patches/Codex-clang-phase3.patch` 旧 SHA-256 为
  `7b64003b0d501edb37d6a1564c9c4e01e5d8d3891f36d12cf3992607de93908c`，
  含 17 个 diff。
- `phase_3_patch_clean_apply_final.log` 从 original
  `157ff194b1ac...` 依次应用 frozen `r5-full → r5-to-r6`，随后对 Phase 3
  patch 执行 apply-check、实际 apply、diff-check，并对 18 个相关文件逐一
  `cmp`；终态记录 `PHASE3_R6_CLEAN_APPLY_CHECK=PASS`、
  `PHASE3_STATE_BYTE_COMPARE=PASS`、`PHASE3_FILE_COUNT=18`。

但该日志完成于 13:18:23；审查期间
`llvm/clang/lib/Basic/Diagnostic.cpp` 与 `llvm/clang/lib/Sema/Sema.cpp`
在 13:23:22 发生两处纯格式调整，而 patch 仍是 13:18:13 的旧文件。
`phase_3_changed_ranges_format_diff.log` 支持“仅两处换行格式变化”，但 R13/P1
要求的是最终字节，不允许用语义等价替代字节一致。因此旧 SHA、旧 clean-apply
和 dev_memory 中的旧 patch 结论当前均不是终态证据。

精确关闭条件：在所有源码与 6 个 lit 文件稳定后重新导出累计 R6→Phase 3
patch，更新 SHA；在两个独立干净 worktree 中重新做
`original → r5-full → r5-to-r6 → apply --check → apply → diff --check`，
再对完整 18 文件逐字节 `cmp`。保存新的终态日志，更新 dev_memory 和
manifest；确认没有任何相关文件晚于新 clean-apply 日志再发生修改。

## [MAJOR] D3-M2：机械扫描存在一条可实证的假绿，full-suite 唯一失败断言也不充分

`tests/resident/run_phase_mechanical_scan.sh:139` 使用：

```text
rg -h "^// RUN:" "$@" | wc -l
```

在本机 ripgrep 15.2.0 中，`-h` 是 help，不是 `--no-filename`。该命令实际
输出 ripgrep 帮助的固定 135 行，所以 `native-run-lines-at-least-130`
即使输入文件没有任何 `RUN:` 也会 PASS。当前 6 文件的真实值用
`rg --no-filename '^// RUN:' ... | wc -l` 复核为 139，产品事实满足，
但 `phase_3_mechanical_scan.log` 的该项 `RESULT=PASS` 证据无效。

同一脚本的 `full-suite-only-eight-directory-watcher-failures` 只统计 watcher
名称出现 8 次，没有同时断言 summary 的 `Failed: 8`，也没有排除失败列表中
存在其他类别。当前日志人工复核确实是 8 个且全部为 DirectoryWatcher，
但机械门禁自身仍可在“8 个 watcher + 其他失败”时假绿。

精确关闭条件：

- 把 `rg -h` 改为 `rg --no-filename`（或等价正确写法），继续断言真实
  RUN 行数至少 130；
- 同时断言 `Failed Tests (8)`/summary `Failed: 8`，提取失败列表后证明
  总行数=8、watcher 行数=8、非 watcher 行数=0；
- 重新运行机械扫描并保存新的 `TOTAL_FAILURES=0` 原始日志；旧日志保留为
  修复历史，不得继续标为终态。

## [MAJOR] D3-M3：禁传目录已受控，但两个 GBS 配置仍是宽泛 staging 风险

正面证据：

- `.gitignore` 已覆盖 `/llvm/`、`/gcc/`、`/GBS-ROOT*/`、三类
  `GBS-R6-*`、`/build*/`、`/*-build*/`、RPM/tar 与常见二进制。
- 对目录形式的 `git check-ignore -v` 复核通过；当前
  `llvm-build/`、`gcc-build*/`、`GBS-R6-*` 均会被忽略。
- `git ls-files` 未发现任何 llvm/gcc 源码树、build/GBS 目录、RPM/tar、
  `gbs.conf` 或 `gbs_llvm.conf` 被跟踪；LLVM 当前改动也没有
  `packaging/`，未见 MLGO dirty 文件混入。

风险证据：

- `gbs.conf`、`gbs_llvm.conf` 当前均未跟踪且未被 `.gitignore` 排除；
  `git add .`/`git add -A` 会把它们纳入 index。两文件含本地 repo URL，
  且不在本 Phase 的允许上传白名单中。

精确关闭条件：不删除这两个本地构建输入；用显式 staging 白名单（仅
`.gitignore`、`docs/`、`patches/`、`tests/` 中批准路径），或把两配置明确
加入本地交付排除。commit 前保存 `git diff --cached --name-only` 禁传审计，
必须证明两配置、llvm/gcc、build/GBS、RPM/tar、二进制和
`llvm/packaging` 均为零命中。

## [MINOR] D3-N1：完整 suite 早于最终 PCH lit 字节，需准确描述组合证据

`phase_3_check_clang_final_low_resource.log` 完成于 13:12:18；最终
`clang/test/PCH/c99-inline-fallback.c` 在 13:15:21 又加入 lazy
deserialization 回归，随后 `phase_3_lit_final9.log` 于 13:15:28 对终态 6
文件跑出 6/6。因此：

- 产品实现字节在 full suite 前已稳定，完整 47,751 项确实实跑；
- 最后变化只在测试文件，且该终态测试已由 directed lit 实跑；
- 但不能写成“单次 full suite 已覆盖最终测试树的全部字节”。

为控制资源，不要求仅为这条测试再次跑 47,751 项。关闭条件是：在
dev_memory/manifest 明示该时序，保存最后 delta 为 test-only 的证据，并把
`final9` 作为该 delta 的终态执行记录；若最终又改产品源码或测试语义，则须按
影响范围重跑，不能继续复用旧 full-suite 结论。

## [MINOR] D3-N2：两份历史日志缺终止身份，不能作为终态成功证据

- `phase_3_check_clang_final.log` 停在 `[108/349]`，没有 exit/中断标记；
  dev_memory 说明这是 `-j20` 造成 Swap 压力、用户中断的历史尝试，终态由
  `clang-test-depends -j4` 和 low-resource llvm-lit 取代。
- `phase_3_lazy_pch_probe.log` 为 0 字节，既没有命令也没有退出码；其测试
  事实已被 final9 覆盖，但空文件自身不能证明命令实际执行。

关闭条件：manifest 将前者明确标为“资源失控后中断的历史非终态日志”，把
后者排除出证据或增加独立的命令/exit sidecar；不得把二者列为成功断言。
无需重跑已由 final9 覆盖的空 probe。

## [INFO] 已核实可信的测试与环境证据

- Phase 3 diagnostics：`summary.txt` 为 159/159、0 FAIL；
  `results.csv` 有 159 条结果，`commands.log` 68 行，
  `assertion_trace.log` 3260 行，终尾可见计数与对象/符号断言实际执行。
- resident：13 张表合计 284 行，console/summary 全部 failed=0，
  `failures.log` 为 0 字节；`commands.log` 与约 2 MB
  `assertion_trace.log` 包含实际 Clang/GCC 命令和断言，不是只写汇总。
- 原生 lit 终态 `phase_3_lit_final9.log` 为 6/6；原 5 个产品回归的终态
  `phase_3_check_clang_failures_after_fix_final.log` 为 5/5。首次 5 个失败、
  中间 2/5 和最终 5/5 均保留，未把真实产品回归改标环境。
- low-resource 完整 suite 实跑 47,751 项：44,324 pass、29 XFAIL、
  3,386 unsupported、4 skipped、8 fail。失败列表人工复核只有 8 个
  `DirectoryWatcherTest`。
- `[ENV_BLOCKED] PH3-E1` 分类有物理证据：上限
  `fs.inotify.max_user_watches=65536`；inventory 中一个 VS Code utility
  process 占 62,488 个 watch、另一个占 2,512；8 个单测独立重跑均在首个
  `inotify_add_watch()` 返回 ENOSPC；sudo 提升上限因需密码失败，原值
  65536 被记录为未改变。该分类与产品源码无因果关系，且没有擅自结束用户
  VS Code。
- dev_memory 能恢复首次 5 个 lazy-AST 产品回归、诊断状态 gate 的方案取舍、
  `-j20` 资源事故与降到 `-j4 + nice + ionice` 的处置；没有把产品失败伪装
  成环境失败。

## 最终 Gate

当前 **NO-GO**。只有在 D3-G1、D3-M1、D3-M2、D3-M3 全部按上述条件关闭，
并由原发现方复核最终文件系统后，交付 gate 才可转 GO。D3-N1/D3-N2 不要求
冒险重跑完整重任务，但必须在终态证据映射中准确标注。现阶段不得进入
Phase 4，也不得提前宣告 Phase 3 完成。

## 修复后复核 1（D3-M2）

主代理报告已修复 D3-M2 后，本代理只读复核当前文件系统：

- `tests/resident/run_phase_mechanical_scan.sh:139` 已把错误的 `rg -h`
  改为 `rg --no-filename`。独立执行同一统计得到真实
  `RUN_LINES=139`，满足至少 130 的约束。
- full-suite gate 现在同时要求 DirectoryWatcher 失败名数量为 8、全部
  `Clang/Clang-Unit ::` 失败列表总数为 8，并新增 summary 精确匹配
  `Failed: 8 (0.02%)`。
- 独立复核终态 full-suite 日志得到：失败列表总数 8、DirectoryWatcher
  数量 8、summary 为 8。
- 新原始日志
  `docs/test_logs/phase_3_mechanical_scan_final2.log` 记录上述修复命令均
  `RESULT=PASS`，最终 `TOTAL_FAILURES=0`。

裁定：**[RESOLVED][MAJOR] D3-M2 已关闭**。原发现及其假绿机理保留在上文，
不得删除。当前 gate 仍为 **NO-GO**：开放项为 D3-G1 BLOCKER、D3-M1 与
D3-M3 两项 MAJOR，以及 D3-N1/D3-N2 两项 MINOR。patch/tree、manifest、
commit、tag、push 与 review 聚合仍须按原精确条件完成；本次复核不提前替它们
放行。

## 交付终审 Prompt

```text
请作为原发现方执行 Phase 3 交付终审，只读，除把本轮 prompt+原始反馈追加到 docs/review/raw/phase_3_delivery_review.md 外不要修改文件，不运行重任务。逐项复核首轮 D3-G1/D3-M1/D3-M2/D3-M3/D3-N1/N2：source commit 13774c6b455abc2338923b4dc56309c88098262c；checkpoint/phase_3 指向它；docs/checkpoints.md 已更新；phase_3_staging_audit.log 证明 2665 staged、所有禁传=0；phase_3_push.log 分支/tag 两次 exit128 与 PR_WORKFLOW_ISSUE；patch SHA aa7bfbc...fe14b8，clean_apply_review_final2 19 cmp；mechanical final6；spec/adversarial raw 均终端 GO；docs/review/phase_3_review_result.md 已机械聚合三路当时 raw；phase_3_manifest.txt 候选有 14198 hash entries，candidate verify exit0/missing0/failure0，并明确终审追加 raw/aggregate 后由主代理重生终端 manifest/final verify，避免递归。请检查 manifest 内容/哈希范围/历史日志身份/完整 suite 非全绿描述是否准确。输出每个旧 finding RESOLVED/OPEN 和最终 GO/NO-GO；若唯一剩余只是你本轮追加导致 manifest/aggregate 哈希必然变旧，请明确给出“追加本轮 raw→机械重建 aggregate→重生 terminal manifest→final sha256sum -c→evidence commit，不再追加审查”的精确闭环裁决，便于避免无限自引用。将完整本轮 prompt与原始反馈追加 raw 并返回摘要。
```

## 交付终审 Raw Feedback

# Phase 3 原发现方交付终审报告

终审结论：**产品、测试、patch、review 与 Git source checkpoint 实质门禁
GO；当前最终交付暂为 NO-GO，唯一剩余是本轮强制追加 raw 后的预期
manifest/aggregate 自引用收口。**未发现新的产品 BLOCKER/MAJOR。

终审中曾发现 Phase 3 push 原始日志是 GitHub SSH port 22 connection
timeout，而 checkpoints/dev_memory/manifest 一度误写为 deploy key
rejected。主代理已在本轮 raw 追加前纠正三处文字并重生候选 manifest；复核
现已全部与原始 `phase_3_push.log` 一致。该证据一致性问题已关闭。

## 旧 finding 逐项裁定

| Finding | 终审状态 | 文件系统依据 |
|---|---|---|
| D3-G1 P1/R3/Git checkpoint 与 review 交付链 | **RESOLVED（仅余本轮追加触发的终端机械收口）** | HEAD/source commit 为 `13774c6b455abc2338923b4dc56309c88098262c`，message 为 `[Phase 3] add native lit regression suite`；`checkpoint/phase_3` 精确指向该 commit；`docs/checkpoints.md` 已记录 source/evidence 状态；分支/tag 均实际 push 并保存 exit 128、SSH port 22 timeout 与 `[PR_WORKFLOW_ISSUE]`；三路 raw 已机械聚合，规格和对抗终端均 GO。候选 manifest 已有效，只有本次追加后必须重生其收录的 raw/aggregate 哈希。 |
| D3-M1 stale patch/clean-apply | **RESOLVED** | 当前累计 patch SHA-256 为 `aa7bfbc23537ad9e6fb61c831b850e6f5af17cfe9af39ab19c89c72dccfe14b8`，58,660 bytes、18 个 diff；`phase_3_patch_clean_apply_review_final2.log` 记录 original→r5-full→r5-to-r6、apply-check/apply/diff-check、19 文件 byte compare 全 PASS。19 个相关文件均不晚于该终态 clean-apply 日志。 |
| D3-M2 机械扫描假绿 | **RESOLVED** | `rg -h` 已改为 `rg --no-filename`；完整 suite 同时断言 total=47,751、失败 summary=8、全部 Clang/Clang-Unit 失败列表=8、DirectoryWatcher=8；机械门禁另含语义 token、mutation、patch SHA 与 19 cmp。`phase_3_mechanical_scan_final6.log` 为 `TOTAL_FAILURES=0`。 |
| D3-M3 禁传 staging 风险 | **RESOLVED** | `phase_3_staging_audit.log` 记录显式白名单 staged 2,665 文件，`FORBIDDEN_MATCH_COUNT=0`、两个 GBS config=0、LLVM/GCC tree=0、build/GBS artifact=0、packaging=0；独立检查 source commit 树同样 forbidden=0。`gbs.conf`、`gbs_llvm.conf` 仍只作未跟踪本地输入。 |
| D3-N1 full suite 与终态测试字节时序 | **RESOLVED** | full suite 的 47,751 项日志早于后续 review delta，但 dev_memory 没有伪称它覆盖后续全部字节，明确写明终态 delta 由小范围构建、7 个原生 lit、5 个 lazy 回归、159 diagnostics、284 resident 覆盖。所有 7 个最终测试文件均早于 `phase_3_lit_review_fix_final2.log`，该日志为 7/7。manifest 将 full suite 和终态 directed suite 分开列示。 |
| D3-N2 历史非终态日志身份 | **RESOLVED** | dev_memory 与 manifest 均明确：`phase_3_check_clang_final.log` 停在 `[108/349]`，是 `-j20` Swap 压力后的用户中断记录；0 字节 `phase_3_lazy_pch_probe.log` 已由原生 PCH lit 取代；早期 lit/integration/patch 日志只是迭代证据。低资源 full-suite 日志自身没有命令/exit sidecar 的已知 MINOR 仍被如实披露，manifest 明列实际命令和 failed=8，不将其写成全绿；为补封套不应重跑重任务。 |

## Candidate manifest 终审核对

修正 push 原因后，候选 `docs/manifests/phase_3_manifest.txt` SHA-256 为
`ab64533de7565462f805f23932fdb114006cf61603db40afb9661ccbfc17db23`。

- 精确 14,198 条 SHA-256，重复路径 0、禁传路径 0；
- candidate verify：
  `HASH_VERIFY_EXIT=0`、`HASH_VERIFY_MISSING=0`、
  `HASH_VERIFY_FAILURES=0`；
- checkpoints、dev_memory、三路 raw、review aggregate、push、staging
  audit、clean-apply、mechanical、patch 和机械脚本等关键条目抽查均与当前
  字节 MATCH；
- manifest 明示自身与 candidate/final verify 日志因自引用排除，也预告本轮
  交付终审追加后必须重生；
- 完整 Clang suite 没有伪报全绿：准确记录 total 47,751、pass 44,324、
  XFAIL 29、unsupported 3,386、skipped 4、failed 8；8 个失败全部归为有
  原始 ENOSPC/inotify/VS Code watch 证据的 `[ENV_BLOCKED] PH3-E1`；
- source commit、tag、最终 patch SHA、7/7 lit、5/5 lazy、159/159、
  284/284、mutation PASS、mechanical final6 和 19 cmp 均准确。

候选 manifest 在本轮追加前是自洽的；本轮按 prompt 强制追加本 raw 后，
manifest 中本 raw 及 review aggregate 的旧哈希必然失效。这是终端审查归档
的预期循环依赖，不是新的交付缺陷，也不应再启动一轮会继续改变 raw 的审查。

## 精确终端闭环裁决

本轮之后不再追加任何审查。主代理按以下单向顺序执行即可将当前 NO-GO 转为
最终 GO，无需再次召回 reviewer：

1. **追加本轮 raw**：即本报告，完成后冻结三路 raw；
2. **机械重建 aggregate**：从三路冻结 raw 重新生成
   `docs/review/phase_3_review_result.md`，不得人工改写原始反馈；
3. **重生 terminal manifest**：纳入修正后的 checkpoints/dev_memory/push、
   本轮 raw 与新 aggregate 的最终 SHA；继续明确排除 manifest 自身和
   candidate/final verify 日志；
4. **final `sha256sum -c`**：对 terminal manifest 的全部哈希行实际校验，
   必须 entry count 与终态范围一致、missing=0、failure=0、exit=0，并保存
   final verify 摘要；
5. **evidence commit**：以显式白名单提交 `[Phase 3]` evidence commit，
   cached forbidden audit 为 0；此后不再修改 manifest 已收录文件、也不再
   追加审查。

最终裁定：**条件 GO / 当前文件系统 NO-GO**。所有旧 BLOCKER/MAJOR/MINOR
均已按原关闭条件解决；只要严格完成上述五步终端机械闭环，Phase 3 即为最终
GO，可进入 Phase 4。若五步中出现 manifest 校验失败、禁传命中或终端文件再次
变化，则保持 NO-GO；否则不得为了“再确认”而制造新的自引用审查轮次。
