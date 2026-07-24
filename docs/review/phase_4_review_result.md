# Phase 4 独立审查原始记录

说明：三名 subagent 的 prompt、首次反馈和原发现方复审均由代理直接写入
`docs/review/raw/`。本文件先登记审查策略与处置，再按固定顺序机械拼接
raw；附录字节不由主代理改写，最终裁定以每路 raw 的最后一轮结论为准。

## 审查策略

1. 规格/packaging：攻击冻结架构模型、Patch0/Patch1 顺序、MLGO 隔离与 PR-4 范围；
2. 对抗/测试：攻击 RPM provenance、wrapper 可变路径、CSV/日志假绿、双目标和资源归因；
3. 交付/证据：攻击禁传 staging、clean apply、commit/tag/push、manifest 与递归哈希。

## 处置登记

- 规格 MINOR：修正“双方架构构建”笔误；冻结 design 的 R6 与控制工单 R7 命名漂移按 design 自身“细节以附件 B 为准”处理，实际执行更严格 R7/284，原发现方终审 GO。
- 对抗 MAJOR P4-A1：机械门禁由 grep PASS 强化为实际 RPM/SRPM sha256、payload/extracted 比较、CSV/results 结构重算、commands 编译器路径检查和现场双目标重放；原发现方终审 GO。
- 对抗 MINOR P4-A2/A3/A4：当前 wrapper 重放 284/159 并绑定脚本 SHA；双目标增加 COMDAT；资源原因改为事后无法唯一归因，三项均由原发现方关闭。
- 交付 D4-G1：首次审查登记有序终端门禁；source commit/tag/push 与候选 manifest 完成后，原发现方终审将 D4-G1 判为 RESOLVED，并规定不再审查、只执行单向机械尾部。

## 逐字原始附录

以下 raw 按规格、对抗、交付顺序机械拼接。


===== RAW FILE: docs/review/raw/phase_4_spec_review.md =====

# Phase 4 独立规格 / Packaging 审查（Raw）

## PROMPT 原文

开始 Phase 4 独立规格/packaging 审查。请只读审查（除了你自己的 raw 审查文件，不得修改产品、测试、其他文档）：对照 docs/design.md Phase 4、docs/llvm_optimize_docs/m1-workorder-v2.md PR-4、docs/llvm_optimize_docs/operation-package/README.md 与 llvm/packaging 实况，检查：(1) 单个 x86_64 host LLVM RPM + ARM/AArch64 后端的架构解释是否严格正确；(2) Patch0 R6、Patch1 Phase3 顺序和累计语义；(3) MLGO dirty 文件未污染；(4) 双目标、--help、284/284、159/159 是否满足 PR-4；(5) docs/dev_memory/phase_4.md 与 docs/phase_4_spec_test_mapping.md 是否夸大或漏项。必须检查实际文件/日志，不接受文字声明。把本消息作为 PROMPT 原文、你的完整未经主代理改写的审查、严重级别（BLOCKER/MAJOR/MINOR）、路径/行号/证据、最终 GO/NO-GO 直接写入 docs/review/raw/phase_4_spec_review.md。若无问题也需写清攻击面和 GO。完成后只通知我路径与结论。

## Raw Feedback

审查日期：2026-07-24

审查方式：独立、只读。除本 raw 文件外未修改产品、测试或其他文档；未重跑 GBS、编译或测试重任务。结论来自规范原文、当前 Git/文件状态、实际构建日志、实际 RPM、实际解包二进制、实际 ELF 对象和测试结果文件的交叉检查，而不是开发记忆中的结论声明。

### 最终结论

**GO**

- BLOCKER：0
- MAJOR：0
- MINOR：1

剩余 MINOR 是非阻断的规范/文档措辞问题，不否定当前 Phase 4 产物已经满足 PR-4。单个 x86_64 host LLVM RPM 的解释正确；Patch0/Patch1 顺序和累计语义正确；MLGO/manifest 未污染；双目标、driver/cc1 help、284/284 和 159/159 均有实物或原始结果支持。

### 审查中已闭环：`--help`/双目标命令可追溯性

状态：**CLOSED，不计入最终严重级别**

路径/行号：

- `tests/phase4/run_rpm_help_and_dual_target.sh:1-66`
- `docs/test_logs/phase_4_rpm_help_and_dual_target_final2.log:1-19`
- `tests/phase4/run_phase4_mechanical_scan.sh:139-160`
- `docs/test_logs/phase_4_mechanical_scan_final3.log:194-222,384`

证据：

1. 初审时旧汇总日志 `phase_4_rpm_help_and_dual_target.log` 没有保留精确命令。审查期间新增永久 runner；我检查其实际实现，而不是接受更新声明：
   - `run_rpm_help_and_dual_target.sh:5-10` 从显式 RPM root 解析 wrapper、smoke 源和 RPM `llvm-readelf`；
   - `:17-27` 逐条记录并用相同 `RPM_CLANG_ROOT`/`RPM_CLANG_TARGET` 执行命令；
   - `:33-41` 分别真实执行 driver `--help` 与 direct `-cc1 --help`；
   - `:43-65` 分别用 `armv7l-linux-gnueabihf`、`aarch64-linux-gnu` 编译，并从实际对象检查 ELF machine 和 `FUNC WEAK HIDDEN f.c99if`；
   - `:11-15` 拒绝复用已有工作目录，降低陈旧对象假绿风险。
2. 新终态日志 `phase_4_rpm_help_and_dual_target_final2.log:3,6,9-10,14-15`
   保留六条完整命令；`:4-8` 是两层 help 的实际匹配行及 PASS；`:11-18`
   是两个对象的实际 `llvm-readelf` 输出及 PASS；`:19` 为聚合 exit 0。
3. 我只读检查了该 runner 新生成的
   `GBS-PHASE4-Codex/rpm-help-dual-replay-final/armv7l.o` 与
   `aarch64.o`。`file`/`readelf` 分别给出 ELF32 ARM 和 ELF64 AArch64，符号表均含
   `FUNC WEAK HIDDEN f.c99if`。对象 SHA-256 分别为：
   - ARM：`28ee8c39af935107e6a394a83e7073645891d2975abc4af4c2ff5730b20743ed`
   - AArch64：`cc136fc99984e6e4f6c62b88760b1b8bcc9a8f1401bcc6607ca570a0aa9e845d`
4. 我直接从
   `clang-21.1.1-1.x86_64.rpm` 的 cpio payload 流中读取 `usr/bin/clang-21`
   并计算 SHA-256，结果为
   `bfacd9dca08bab6adf444fd63c8af1af381af693a10c46fd2f0f1e3ccf3d46b1`；
   它与解包目录实际 `usr/bin/clang-21` 及新日志 `:2` 完全一致。
5. `phase_4_mechanical_scan_final3.log:219-222` 新增六条命令记录数量门禁，`:384`
   为 `TOTAL_FAILURES=0`。机械扫描仍不会重放 runner，但永久 runner、拒绝复用目录、
   完整封套日志及新实物已把初审缺口充分闭环。

### MINOR-1：规范骨架存在 R6/R7 命名漂移，开发记忆另有一个文字笔误

严重级别：**MINOR**

路径/行号：

- `docs/design.md:59,72-73`
- `docs/llvm_optimize_docs/m1-workorder-v2.md:20-21`
- `docs/dev_memory/phase_4.md:9`
- `docs/phase_4_spec_test_mapping.md:17,34-51`

证据：

1. `docs/design.md:73` 的 Phase 4 骨架写“R6 全套常驻断言”，而控制性的工单 PR-4 在 `m1-workorder-v2.md:21` 明确写“R7 全套常驻断言”。不过 `docs/design.md:59` 已明确各 Phase 范围/断言细节以附件 B 的对应 PR 章节为准，所以控制要求仍然明确为 R7。
2. 当前 mapping 没有借较弱的 R6 措辞降级，而是在 `:17` 明确映射“R7 全套”，并在 `:34-51` 列出 13 表、合计 284。实际日志也确实覆盖这 13 表。因此这是上层骨架的命名漂移，不是实现漏项。
3. `docs/dev_memory/phase_4.md:9` 写成“双方架构构建”，上下文显然应为“双架构构建”。`:12-17` 随即给出了正确且无歧义的单 host RPM/双 backend 定义，故不影响技术结论。

建议：后续文档收口时把 `design.md:73` 的 R6/R7 表述与控制工单统一，并把“双方架构构建”改为“双架构构建”。当前实际执行的是较严格的 R7/284 项口径，因此仍为 GO。

## 五项逐条核验

### 1. 单个 x86_64 host LLVM RPM + ARM/AArch64 后端：正确

规范依据：

- `docs/llvm_optimize_docs/operation-package/README.md:26-32` 明确说 GCC 两份 spec 是运行于 x86_64 host 的交叉编译器；LLVM 同样是 x86_64 host compiler，包含 ARM 与 AArch64 backends，因此从 `llvm.spec` 只构建一次。
- 同文件 `:69-83` 的 LLVM verified export command 是
  `gbs ... build -A x86_64 ... --spec llvm.spec`。
- `docs/design.md:59` 说明 Phase 细节以附件对应 PR 为准，故不能把 `design.md:73` 的“双方/双架构构建”误解为两个 target-native LLVM RPM。

实际 packaging/build：

- `llvm/packaging/llvm.spec:220-223` 的 x86_64/i686 分支设置
  `LLVM_TARGETS_TO_BUILD='X86;ARM;AArch64;BPF'`。
- `docs/test_logs/phase_4_gbs_x86_64_build.log:1` 是实际
  `gbs ... build -A x86_64 ... --spec llvm.spec` 命令，`:25` 是
  `BUILD_ARCH=x86_64...`。
- 同日志 `:543` 的实际 CMake 命令同时包含
  `LLVM_HOST_TRIPLE=x86_64-tizen-linux-gnu` 和
  `LLVM_TARGETS_TO_BUILD=X86;ARM;AArch64;BPF`。
- 同日志 `:17018-17039` 只生成 x86_64 binary RPM，`:17054` 为一个成功 package，`:17066` 为 exit 0。
- 实际 ARM/AArch64 对象的 ELF machine 和 weak hidden fallback 符号已在“审查中已闭环”一节独立复核。

`llvm.spec:224-233` 仍保留 armv7l/aarch64 条件分支是原有通用 spec 能力，并不改变本次实际选中的 x86_64 分支，也不构成 PR-4 要求再构建两套 native LLVM RPM。`docs/dev_memory/phase_4.md:12-22` 与 `docs/phase_4_spec_test_mapping.md:22-32` 对此解释严格正确，没有夸大。

### 2. Patch0 R6、Patch1 Phase3 顺序及累计语义：正确

当前实况：

- `llvm/packaging/llvm.spec:40-41`：
  - Patch0 = `clang-c99-inline-fallback-r6-full.patch`
  - Patch1 = `Codex-clang-phase3.patch`
- `llvm/packaging/llvm.spec:157-160` 在 `%prep` 中先 `%patch0 -p1`，再
  `%patch1 -p1`。
- 实际 GBS 日志 `phase_4_gbs_x86_64_build.log:468-478` 也按 Patch #0、
  Patch #1 顺序应用，不只是 spec 静态声明。

字节和累计语义：

- 当前 Patch0 SHA-256：
  `670e0153a834df628505d61b800e4f72929f677fbaf159fd92db43c7379330bd`，
  与冻结 operation-package 的 R6 full patch `cmp` 结果为 0。
- 当前 Patch1 SHA-256：
  `aa7bfbc23537ad9e6fb61c831b850e6f5af17cfe9af39ab19c89c72dccfe14b8`，
  与 `patches/Codex-clang-phase3.patch` 的 `cmp` 结果为 0。
- `docs/test_logs/phase_4_packaging_patch_validation.log:7-10` 记录资产逐字节一致、原始 LLVM → R6 → Phase3 实际 apply 成功，且最终 19 个源码/测试文件与 Phase 3 开发树逐字节一致。
- 构建克隆 `GBS-PHASE4-Codex/llvm-package/packaging/` 中的 spec、Patch0、
  Patch1 与当前三文件逐字节相同；因此正式 GBS 不是从另一套 packaging 输入构建。
- `patches/Codex-llvm-packaging-phase4.patch` 当前 SHA-256 为
  `6cc16424e71ffb6e5b383c6bc3df6c639c8a867c611769d9a0b3c3cd2799f7b4`，
  只含上述两个 patch 资产和 `llvm.spec` 三个路径。该值与
  `phase_4_packaging_export.log:3-5`、clean-apply 日志一致。

所以 Patch1 的语义是“在冻结 R6 full 状态之上补齐 Phase 1–3 累计增量”，不是把两个彼此独立的 full patch 错误叠加。

### 3. MLGO dirty 文件未污染：正确

实际检查：

- 当前 `git -C llvm status --short packaging` 只有：
  - `M packaging/llvm.spec`
  - `?? packaging/Codex-clang-phase3.patch`
  - `?? packaging/clang-c99-inline-fallback-r6-full.patch`
- `llvm.manifest` 和三个 MLGO model 不在 dirty 列表。
- `docs/test_logs/phase_4_packaging_baseline.log:6-9` 的冻结哈希与当前重新计算完全一致：
  - manifest：
    `55449a170ea90537532d2fd52a2e2f7c9a53dbcb6b1894c8a321c53a8685524d`
  - ARM model：
    `dd468cce897c7f578b38668e9d869c6785f3fdbcf97879fd7775b430bd0a3a9a`
  - AArch64 model：
    `76f896dfdce3fa19d0ed467554ed3a643f062f52b4a4db81f576d04c469014a1`
  - x86 model：
    `6c221a08aa63f80c3d82713ba968125797f16351c258a174fc0eec6fdffdbf43`
- `phase_4_mechanical_scan_final3.log:39-57` 又从当前文件系统重算三模型哈希并检查 packaging dirty 路径，全部 PASS。

`docs/dev_memory/phase_4.md:24-36` 和 mapping `:8-10` 对“只改三文件、未污染 MLGO/manifest”的陈述与实况一致。

### 4. 双目标、`--help`、284/284、159/159：满足 PR-4

GBS/RPM：

- `phase_4_gbs_x86_64_build.log:10625` 为 `[7441/7441]`；
  `:17054` 成功 package 数为 1；`:17066` exit 0。
- `phase_4_gbs_x86_64_rpm_sha256.log:3-25` 实际列出 22 binary RPM 加 1 SRPM。
  我对现存 23 个路径重新计算，均与日志哈希一致。
- `phase_4_rpm_runtime_dependencies.log:2-20` 显示最终动态依赖均解析、Clang
  21.1.1、target 为 x86_64-tizen-linux-gnu、InstalledDir 指向 RPM 解包根。

Help 与双目标：

- 永久 runner `tests/phase4/run_rpm_help_and_dual_target.sh:33-65` 可从显式 RPM root 重放完整 help/双目标检查。
- `phase_4_rpm_help_and_dual_target_final2.log:3-8` 有 driver 和 direct cc1 的完整命令、选项输出及双 PASS。
- 同文件 `:9-18` 有两条带显式 RPM root/target 的编译命令、RPM `llvm-readelf` 命令、ARM/AArch64 machine 与两个 weak hidden `f.c99if`。
- 两个现存 ELF 对象和 RPM payload binary hash已独立复核，结果与日志一致。
- 初审的完整命令记录缺口已由 final2 runner/log 闭环。

284 项常驻断言：

- `phase_4_rpm_resident_final_console.log:1` 明确设置：
  - `RPM_CLANG_ROOT=.../rpm-root-x86_64`
  - `CLANG=tests/phase4/rpm-clang-wrapper.sh`
  - `READELF`、`AR`、`OBJDUMP` 均指向 RPM 解包根
- `tests/phase4/rpm-clang-wrapper.sh:4-22` 要求 `RPM_CLANG_ROOT`，并最终
  `exec "$RPM_CLANG_ROOT/usr/bin/clang"`；不是开发树 Clang。
- resident `commands.log` 中 331 条 Clang 调用都经该 wrapper；suite 中的 GCC
  命令是常驻交叉编译器/互操作矩阵的既定组成，不是用 GCC 替代 RPM Clang。
- 我对 13 个 CSV 重新按“总行数减表头”计数，依次为
  44+48+76+12+4+25+4+6+6+32+16+6+5 = **284**，每表均无 `,fail,`。
- console `:2-16` 同样逐表给出 failed=0，最终 `RPM_RESIDENT_EXIT=0`。

159 项诊断：

- `phase_4_rpm_diagnostics_final2/commands.log` 的 67 条编译命令全部经同一 RPM
  wrapper；`assertion_trace.log` 记录实际命令执行和逐项断言，不只是 summary。
- `phase_4_rpm_diagnostics_final2/results.csv` 含 159 个 PASS 数据行、0 FAIL；
  `summary.txt:1-3` 为 total=159、pass=159、fail=0。
- 首轮 `phase_4_rpm_diagnostics_final/summary.txt:1-3` 的 155/159、4 FAIL 没有被删除。
  四份失败 stderr 均明确是 direct cc1 拒绝
  `-resource-dir=<path>`；当前 wrapper `:14-18` 改用分离参数
  `-resource-dir "$resource_dir"`。这与 `docs/dev_memory/phase_4.md:110-118`
  的说明一致。

因此 PR-4 的“非冒烟”要求已由完整 284 项 resident suite 实现；159 项诊断复跑是额外的回归证据，不替代 284 项。

### 5. `phase_4.md` 与 mapping 是否夸大或漏项

结论：除 MINOR-1 已指出的措辞问题外，**没有发现实质性夸大或 PR-4 漏项**。

- 架构模型：`phase_4.md:7-22`、mapping `:22-32` 与冻结 README 和实际 x86_64
  CMake targets 一致。
- Packaging：`phase_4.md:24-51` 的三文件、patch SHA、clean apply、41 条嵌入补丁 whitespace warning 均与实际 patch/日志一致；没有隐瞒 warning。
- 构建：`phase_4.md:53-82` 的命令、7441/7441、4326 秒、22+1 RPM、关键哈希、运行依赖和 binary SHA 均可从实际日志/产物复核。
- 测试：`phase_4.md:84-130` 与 mapping `:14-20,34-51` 的永久 runner、help、双目标、284、
  155→159 和机械 final3 结果均与实际文件一致。
- mapping `:11` 把 armv7l/aarch64/x86_64 `--export-only` 记为额外 source-export
  预检；它没有把前两个误称为正式 native LLVM build，`:24-32` 明确正式判据只有一次
  x86_64 host build 加双后端对象，因此不构成架构夸大。
- `phase_4_mechanical_scan_final3.log:384` 为 `TOTAL_FAILURES=0`，且该版本已包含
  packaging clean-apply、patch SHA、禁传路径 ignore 和 help/双目标六条命令封套检查。

## 残余攻击面

1. 新 help/dual-target runner 和 final2 日志已保留完整命令，但日志没有记录对象 SHA-256；
   对象位于 ignored 工作区。当前我已独立计算并在本 raw 中记录哈希，持久审计仍应同时保留 RPM/对象。
2. 机械扫描对 GBS/build/help 的若干检查仍是 grep 既有日志标记和命令数量，不是每次重放 runner、
   从 RPM payload 重新提取 Clang 或从 ELF 对象重新计算结论。当前 runner 拒绝复用工作目录，
   且我已检查新实物，故这是残余攻击面而非当前缺陷。
3. `GBS-PHASE4-Codex/` 是被 ignore 的证据工作区；根仓库不会交付 RPM 和两个目标对象。
   持久交付主要依赖日志中的哈希。若需要在另一台机器复验，仍需保留/传递对应 RPM 或提供可按哈希取得产物的仓库。
4. 284 项中包含 GCC、混合链接和 Clang 路径；“在 RPM 编译器上重跑”的正确含义是
   将 suite 的 Clang 槽位全部切到 RPM Clang，而不是删除 suite 固有的 GCC 对照格。
   当前 commands.log 支持这一解释，但摘要文档单独阅读时可能被误读。
5. Packaging delivery patch 嵌入两个冻结 patch，clean apply 会报告 41 条 whitespace
   warning。当前字节身份、实际 apply 和最终状态比较均通过，所以不是功能失败；任何未来“清理”
   这些空白的操作都必须重新核对冻结 patch hash，不能只消 warning。

在上述攻击面已经披露且当前实物交叉验证无矛盾的前提下，最终判定仍为 **GO**。

---

## 轻量修复确认轮

### PROMPT 原文

请做一次轻量修复确认，只读，除把本轮 prompt+原始反馈追加到 docs/review/raw/phase_4_spec_review.md 外不修改其他文件、不跑重任务。原 MINOR-1 中 docs/dev_memory/phase_4.md 的“双方架构”笔误已改为“双架构”，并新增说明：design Phase4骨架R6与附件B/PR4 R7命名漂移，依 design 自身细节以附件B为准，冻结文档不直接修改，实际执行严格R7/284。另有对抗整改更新了 RPM provenance/COMDAT/重放，但不改变 packaging。请裁定原 MINOR 的可修部分 RESOLVED，冻结命名漂移是否可作为已披露非阻断 known drift，并给最终 GO/NO-GO。

### Raw Feedback

复审日期：2026-07-24

复审方式：轻量、只读；未运行构建或测试重任务。除追加本节外未修改任何文件。

#### 复审最终结论

**GO**

- BLOCKER：0
- MAJOR：0
- MINOR：0
- 已接受的 known drift：1（非阻断，不计作未关闭发现）

本结论取代上文初审的“MINOR：1”终态计数。原 MINOR-1 的可修改部分已经
**RESOLVED**；冻结文档中的 R6/R7 命名漂移已被准确披露，且有无歧义的控制优先级，
可作为非阻断 known drift 接受。

#### 1. 可修改笔误：RESOLVED

路径/行号：

- `docs/dev_memory/phase_4.md:9-10`

实际证据：

- 当前文本已是“工单中的‘双架构构建’必须结合冻结操作包……解读”，不再是
  “双方架构构建”。
- 后续 `:12-17` 继续明确一次 x86_64 host RPM build、同时包含 ARM/AArch64
  backends、以两个目标对象作为双架构出口。修复没有改变架构含义。

裁定：原 MINOR 中可直接修改的文字笔误已关闭。

#### 2. 冻结 R6/R7 命名漂移：接受为非阻断 known drift

路径/行号：

- `docs/design.md:58-59,72-73`
- `docs/llvm_optimize_docs/m1-workorder-v2.md:20-21`
- `docs/dev_memory/phase_4.md:24-27`
- `docs/phase_4_spec_test_mapping.md:18,35-52`

实际证据与裁定：

1. 漂移仍客观存在：`docs/design.md:73` 的 SOP 骨架写“R6 全套常驻断言”，
   `m1-workorder-v2.md:21` 的 PR-4 写“R7 全套常驻断言”。
2. 控制优先级不是事后臆测：`docs/design.md:59` 自身明确规定各 Phase
   “范围/断言细节以附件 B 对应 PR 章节为准”。因此附件 B/PR-4 的 R7 是控制要求。
3. `docs/dev_memory/phase_4.md:24-27` 现已逐字披露上述漂移、冻结文档不在本阶段直接
   修改、依 design 自身规则采用更严格 R7，并说明完整执行 13 表 284 项。
4. `docs/phase_4_spec_test_mapping.md:18` 映射的是“R7 全套”，`:35-52` 列出
   13 表并合计 284，没有借 design 的 R6 骨架措辞降低验收范围。
5. 当前 `git status --short` 对 `docs/design.md` 和
   `docs/llvm_optimize_docs/m1-workorder-v2.md` 均为空；冻结依据未被为了消除表面差异而
   擅自改写。

这项漂移已同时满足“原文保留、冲突披露、控制规则明确、实际执行较严格口径”四个条件，
不会造成实现选择或验收范围歧义。裁定为 **accepted known drift**，不再保留 open MINOR。

#### 3. 实际 R7/284 口径复核：PASS

路径/行号/证据：

- `docs/test_logs/phase_4_rpm_resident_review_fix_console.log:1-20` 记录当前
  RPM root、wrapper/runner/RPM Clang SHA，13 表行数分别为
  44、48、76、12、4、25、4、6、6、32、16、6、5，最终
  `RPM_RESIDENT_EXIT=0`。
- 我从当前 `phase_4_rpm_resident_review_fix/*.csv` 重新只读计数：共 284 数据行；
  其中 280 行状态为 `pass`，`targeted_matrix.csv` 的 4 个记录格为明确的
  `record`，没有失败状态。
- `docs/test_logs/phase_4_rpm_diagnostics_review_fix_console.log:1-9` 另记录当前
  wrapper 下 159/159、0 fail；它是补充诊断证据，不替代 284 项 resident gate。

裁定：实际执行没有停留在 design 骨架的 R6 字样，而是满足 PR-4 控制性的 R7/284
非冒烟要求。

#### 4. Packaging 未被对抗整改改变：PASS

当前 `git -C llvm status --short packaging` 仍严格只有：

- `M packaging/llvm.spec`
- `?? packaging/Codex-clang-phase3.patch`
- `?? packaging/clang-c99-inline-fallback-r6-full.patch`

当前重新计算哈希仍为：

- manifest：
  `55449a170ea90537532d2fd52a2e2f7c9a53dbcb6b1894c8a321c53a8685524d`
- ARM MLGO：
  `dd468cce897c7f578b38668e9d869c6785f3fdbcf97879fd7775b430bd0a3a9a`
- AArch64 MLGO：
  `76f896dfdce3fa19d0ed467554ed3a643f062f52b4a4db81f576d04c469014a1`
- x86 MLGO：
  `6c221a08aa63f80c3d82713ba968125797f16351c258a174fc0eec6fdffdbf43`
- Patch0：
  `670e0153a834df628505d61b800e4f72929f677fbaf159fd92db43c7379330bd`
- Patch1：
  `aa7bfbc23537ad9e6fb61c831b850e6f5af17cfe9af39ab19c89c72dccfe14b8`

这些值与初审一致。新增 provenance、COMDAT 和 replay 资产位于 `tests/phase4`、
`docs/test_logs` 及 ignored 工作区，没有扩大或重写 `llvm/packaging` 变更面。

#### 5. 对抗整改的轻量一致性检查：PASS

- `docs/test_logs/phase_4_rpm_provenance_review_fix.log:5-10` 实际记录 23 个唯一 RPM
  路径、22 binary + 1 source、SHA 和仓库文件数检查 PASS；`:11-19` 比较 RPM
  payload 与解包后的 clang/libclang/libLLVM 摘要，三项均 PASS；`:20-26` 记录
  wrapper 执行路径、RPM SHA、四个脚本 SHA 和 exit 0。
- `docs/test_logs/phase_4_rpm_help_and_dual_target_review_fix.log:3-8` 保留 driver/cc1
  完整命令与双 help PASS；`:9-24` 使用相同 RPM root 生成 ARM/AArch64 对象，
  同时验证 ELF machine、weak hidden `f.c99if` 及 `[f.c99if]` COMDAT group；
  `:25` 为 exit 0。
- `docs/test_logs/phase_4_rpm_resident_review_fix_console.log:2-4` 与
  `phase_4_rpm_diagnostics_review_fix_console.log:2-4` 将 RPM Clang、当前 wrapper、
  当前 runner SHA 绑定到重放结果。
- `docs/test_logs/phase_4_mechanical_scan_review_fix2.log` 终态
  `TOTAL_FAILURES=0`；其尾部实际包含 CSV/results 重算、wrapper invocation 数量、
  developer/system Clang 排除、当前 SHA 和顶层命令检查。

这些补强提高了证据 provenance 和可重放性，没有引入新的规格或 packaging 问题。

#### 残余风险

冻结 `design.md:73` 的 R6 字样仍会被只读到单行的读者误解；但同文 `:59` 的控制规则、
PR-4 的 R7 原文、开发记忆的显式披露和当前 284 项实证已形成完整消歧链。若未来允许修订
冻结规范，可在版本化变更中统一名词；在当前冻结纪律下不应为了消除表面漂移直接改写原文。

最终裁定：原 MINOR 可修部分 **RESOLVED**，冻结命名漂移作为已披露的非阻断
known drift 接受，Phase 4 **GO**。


===== RAW FILE: docs/review/raw/phase_4_adversarial_review.md =====

# Phase 4 独立对抗/测试审查

## PROMPT 原文

> 开始 Phase 4 独立对抗/测试审查。请只读审查（除了你自己的 raw 审查文件，不得修改产品、测试、其他文档）：重点尝试击穿 RPM provenance 与假绿空间。核对 GBS log/RPM hashes/extracted runtime，tests/phase4/rpm-clang-wrapper.sh 是否确实调用 RPM clang，driver/cc1 help，ARM/AArch64 ELF machine 与 weak hidden fallback，13 表 284 项是否全由 RPM 编译器执行，诊断 155/159→159/159 的包装器修复是否合理，tests/phase4/run_phase4_mechanical_scan.sh 是否可能漏报/误报，以及资源控制结论。检查实际文件与原始 CSV/log，不接受汇总声明。把本消息作为 PROMPT 原文、完整未经主代理改写的审查、BLOCKER/MAJOR/MINOR、路径/行号/证据、最终 GO/NO-GO 直接写入 docs/review/raw/phase_4_adversarial_review.md。发现 BLOCKER/MAJOR 请给可复现步骤。完成后只通知我路径与结论。

## 审查方式与结论摘要

本次未启动构建或测试，也未修改产品、测试和其他文档。除了逐行读取脚本、
原始 CSV/log 外，执行的均是只读查询：`sha256sum`、`rpm -qp --dump`、
`llvm-readelf`、`file`、`stat`、`rg`、`awk`。

结论：

- BLOCKER：0
- MAJOR：1
- MINOR：3
- 最终结论：**NO-GO**

NO-GO 的原因不是发现 RPM 产品语义错误。相反，当前留在工作区的实物经人工
交叉核验是自洽的。阻断项是机械门禁声称验证“RPM 本身和所有下游断言”，实际
却主要只验证可编辑日志中的 PASS 字符串、行数和“不含 `,fail,`”；因此
`TOTAL_FAILURES=0` 不能承担 RPM provenance/防假绿终态证据。该项可用轻量
只读校验和一次串行、约 26 秒的 resident 重放闭环，不需要重跑 72 分钟 GBS。

## 已确认成立的实物证据

### 1. GBS 构建与 package source

- `docs/test_logs/phase_4_gbs_x86_64_build.log:1` 记录完整命令，含
  `timeout 7200`、`nice -n15`、`ionice -c3`、`mlgo_build_jobs=4` 和
  `_smp_mflags=-j4`。
- 同日志 `:9` 从 tree
  `4f8b70ce1b12c57af36e42d59b3adc7327cd6bc8` 导出；当前
  `GBS-PHASE4-Codex/llvm-package` 的 HEAD 是
  `d9c4bca11ce96371d0d7f007146dc638bdcafbaf`，其 tree 正是该值。
- 当前 package clone、GBS export source 和 `llvm/packaging` 中的两个补丁
  哈希一致：
  `clang-c99-inline-fallback-r6-full.patch =
  670e0153a834df628505d61b800e4f72929f677fbaf159fd92db43c7379330bd`，
  `Codex-clang-phase3.patch =
  aa7bfbc23537ad9e6fb61c831b850e6f5af17cfe9af39ab19c89c72dccfe14b8`。
- 构建日志 `:3092` 是 `ninja -j 4`，`:10625` 到达
  `[7441/7441]`，`:17017-17039` 写出 22 个二进制 RPM 和 1 个 SRPM，
  `:17054` 成功包数为 1，`:17066-17068` 是 exit 0、4326 秒。
- 冻结架构口径成立：`docs/llvm_optimize_docs/operation-package/README.md:28-32`
  明确 LLVM 是一次构建的 x86_64 宿主编译器，包含 ARM/AArch64 后端。因此
  Phase 4 不需要另造 armv7l/aarch64 native LLVM RPM。

### 2. RPM 哈希、payload 与 extracted runtime

- 对 `docs/test_logs/phase_4_gbs_x86_64_rpm_sha256.log:3-25` 的 23 行逐行
  重新执行 `sha256sum -c`，当前 22 个 RPM 和 1 个 SRPM 全部 `OK`。
- clang RPM 实物 SHA-256 确为
  `074ca9b63342338d0291c55e7b8a26490e5a6af4a377ab3162c93cedb24bb248`。
- `rpm -qp --dump` 给出的 payload 摘要与当前解包文件相同：
  `/usr/bin/clang-21 =
  bfacd9dca08bab6adf444fd63c8af1af381af693a10c46fd2f0f1e3ccf3d46b1`，
  `/usr/lib64/libclang-cpp.so.21.1 =
  d0b1f512ce8e52c0138d310874d2889a523ac6fea7bb9212419537d0b960d076`；
  libllvm RPM 中 `/usr/lib64/libLLVM.so.21.1 =
  1bc6eb039b9520c30281fa96957d1eea34cc962213b5f3551d5556172caa3e0c`。
  对解包文件直接 `sha256sum` 得到完全相同的三个值。
- `docs/test_logs/phase_4_rpm_runtime_dependencies.log:3-14` 的动态依赖均已解析，
  libclang-cpp、libLLVM、libxml2 都指向 extracted root；`:16-20` 是
  Clang 21.1.1 和该 extracted root 的 InstalledDir/config。

### 3. wrapper、help 与双目标对象

- 当前 `tests/phase4/rpm-clang-wrapper.sh:4` 强制要求 `RPM_CLANG_ROOT`；
  `:14` 和 `:21` 两条分支都直接 `exec
  "$RPM_CLANG_ROOT/usr/bin/clang"`，没有 developer-tree fallback。
  `:9-10` 只给 extracted libs/bin 提供优先路径。
- `tests/phase4/run_rpm_help_and_dual_target.sh:17-27` 会逐条打印实际 wrapper
  命令并显式传递 RPM root/target；`:33-41` 分别重放 driver/cc1 help，
  `:43-65` 分别产生并检查 ARM/AArch64 对象。
- 最新 `docs/test_logs/phase_4_rpm_help_and_dual_target_final2.log:3-18` 有 6 条
  完整命令、两条 help 命中以及两种 machine/weak hidden 输出。
- 对最新对象再次只读检查：
  `GBS-PHASE4-Codex/rpm-help-dual-replay-final/armv7l.o` 是 ARM，
  `f.c99if` 为 `FUNC WEAK HIDDEN`，并存在 `[f.c99if]` COMDAT group；
  `aarch64.o` 是 AArch64，也满足同样三项。

### 4. resident 284 项的真实含义

- 13 个 CSV 的数据行数精确相加为 284；逐行统计为 280 个 `pass` 和
  `targeted_matrix.csv:14-17` 的 4 个预期 `record`，没有 `fail`。
- `docs/test_logs/phase_4_rpm_resident_final/commands.log` 共记录 700 条命令：
  331 条直接调用 `tests/phase4/rpm-clang-wrapper.sh`，276 条调用 `gcc_r6`，
  4 条调用 extracted RPM `llvm-ar`，其余为执行生成程序。未发现
  `llvm-build/bin/clang` 或直接 `/usr/bin/clang` 的编译命令。
- `tests/resident/run_phase_matrix.sh:33-50` 明确按 cell 在 Clang 与 GCC 间
  分流；`:59-64` 是先记命令再执行。故可成立的结论是“所有 Clang cell 都走
  RPM wrapper”；“284 个 assertion 全部由 RPM Clang 编译”若按字面理解则
  不成立，因为冻结矩阵本来就包含 GCC、混链、静态盘点和 4 个 record cell。

### 5. 155/159 到 159/159

- 首轮的 4 个失败可在
  `docs/test_logs/phase_4_rpm_diagnostics_final/results.csv` 直接定位为
  `pch-chain-blocked.diag`、`pch-cxx-chain-options.rc`、
  `pch-cxx-direct-ast-options.rc`、`pch-direct-ast-blocked.diag`。
- 四个对应 stderr 的第一行均为
  `unknown argument: '-resource-dir=<extracted path>'`，不是产品诊断差异。
- 当前 wrapper 的 cc1 分支在
  `tests/phase4/rpm-clang-wrapper.sh:14-17` 使用两个 argv：
  `-resource-dir "$resource_dir"`。终态相同四项通过，原失败目录也保留。
  该修复小、直接且合理，没有过滤诊断、改写输入或伪造返回码。
- `phase_4_rpm_diagnostics_final2/results.csv` 实际有 159 个 PASS，
  不是只看了 summary。

## MAJOR

### P4-A1：机械扫描无法证明其注释所声称的 RPM provenance，并可接受伪造/损坏的结果表

**位置**

- `tests/phase4/run_phase4_mechanical_scan.sh:121-159`
- `tests/phase4/run_phase4_mechanical_scan.sh:176-201`
- `docs/test_logs/phase_4_mechanical_scan_final3.log:159-222`
- `docs/test_logs/phase_4_mechanical_scan_final3.log:224-382`

**证据**

脚本 `:121-122` 声称“RPM 本身和每个下游断言必须来自成功 GBS 结果”，但：

1. `:131-136` 只数 hash 日志的 23 个文本行并匹配一个硬编码 clang hash，
   不对当前 RPM 执行 `sha256sum -c`，也不要求日志中 23 个路径存在。
2. `:137-140` 只查历史 `ldd/--version` 文本，不比较 RPM payload file digest
   与 extracted `clang-21`、libclang-cpp、libLLVM。
3. `:142-159` 只查 final2 日志中的 PASS marker 和 `COMMAND=` 行数。新增 replay
   runner 使原始证据明显改善，但机械 gate 仍不验证命令中 RPM root、wrapper
   SHA、输出中的 machine/symbol，亦不实际运行该轻量 runner。
4. `:176-182` 对每个 resident CSV 只查“行数正确且没有小写 `,fail,`”。
   `error`、`FAIL`、空状态、重复 ID 乃至 44 行任意文字都会通过；它也不检查
   `commands.log`，所以把全部 Clang 命令换回 developer compiler仍可绿。
5. `:187-195` 只相信手写 summary 的三个 marker，不从
   `results.csv` 重算 159/159；`:196-201` 只确认旧 summary 里有 4 和当前
   wrapper 文本含一个参数形状。

最新 `final3` 的 `TOTAL_FAILURES=0` 只是上述弱谓词全为真。人工审查时当前实物
确实正确，不能把这理解成有人已经伪造；问题在于该 gate 对未来篡改/缺件不能
报错，与 benchmark prompt 的 R13“每条断言实际执行并保留原始输出”以及脚本
自己的 provenance 注释不相称。

**可复现步骤（只在临时目录，勿改工作区证据）**

以下最小反例复现 resident 谓词的假绿；44 行状态全部为 `error`，脚本使用的
两个条件仍返回 0：

```bash
phase4_probe_dir=$(mktemp -d)
phase4_probe_csv="$phase4_probe_dir/address_matrix.csv"
printf 'id,status,detail\n' >"$phase4_probe_csv"
for i in $(seq 1 44); do
  printf '%s,error,forged\n' "$i" >>"$phase4_probe_csv"
done
bash -c '[[ $(($(wc -l <"$1") - 1)) -eq 44 ]] && ! rg -q ",fail," "$1"' \
  _ "$phase4_probe_csv"
printf 'exit=%s\n' "$?"
```

预期输出是 `exit=0`。

RPM 假绿无需运行破坏性步骤即可由源码直接确认：把
`phase_4_gbs_x86_64_rpm_sha256.log` 复制到临时文件后，删除/改名日志所指的
RPM 路径并不会改变 `:131-136` 两个谓词的结果，因为命令从未打开 RPM。

**影响**

这是 Phase 4 的核心出口——RPM 编译器来源与全套常驻断言——的证据门禁缺陷。
在修复前，机械 `TOTAL_FAILURES=0` 不能排除 developer-tree 编译器、缺失 RPM、
错误 extracted payload 或被替换 CSV，因此定为 MAJOR 并阻断 GO。

**建议闭环**

1. 对现存 23 个产物执行实际 `sha256sum -c`，并验证恰为 22 binary + 1 SRPM。
2. 用 `rpm -qp --dump` 将 clang-21、libclang-cpp、libLLVM payload digest
   与 extracted 文件 SHA-256 逐项比较；验证 wrapper 的两个 `exec` 目标。
3. 记录并核对 RPM、extracted compiler、wrapper、runner 的 SHA-256；resident
   终态是在 wrapper 修改前运行的，建议用当前 wrapper 串行重放到新目录
   （历史实测 26 秒、runner 无并行），避免靠可变路径追溯旧脚本内容。
4. 从 CSV 重算：精确 header、唯一 ID、允许状态集合（通常 `pass`，明确的 4
   个 cell 才允许 `record`）、精确合计 284；从 `results.csv` 重算诊断
   159/159；扫描 `commands.log`，确保每个 Clang invocation 都是指定 wrapper，
   且无 developer-tree clang。
5. 对 help/dual replay 日志至少核对 6 条命令的 RPM root/target、实际 clang
   SHA、Machine 和 `FUNC WEAK HIDDEN`；最好同时让 runner/门禁检查 COMDAT。

## MINOR

### P4-A2：终态 diagnostics 缺少顶层 RPM root 命令，且 wrapper 是可变路径

**位置**

- `docs/test_logs/phase_4_rpm_diagnostics_final_console.log:1-6`
- `docs/test_logs/phase_4_rpm_diagnostics_final2_console.log:1-3`
- `tests/phase4/rpm-clang-wrapper.sh:4-24`

失败首轮 console 记录了完整 `RPM_CLANG_ROOT=... CLANG=wrapper ...`；成功终态
console 只有三个 summary 行。终态 `commands.log` 的 67 条编译命令都指向
wrapper，另 1 条是 `readelf`，但 inherited `RPM_CLANG_ROOT` 不在
commands/assertion trace 中。wrapper 的 mtime 是 15:31:26，resident 结束于
15:28:08，故当前 wrapper 也不是 resident 执行时文件的不可变证明。

这不否定 159 项实际执行，也不否定修复正确，只是 provenance 留痕不完整。
在 P4-A1 建议的轻量重放中记录顶层命令和脚本 SHA 即可关闭。

### P4-A3：双目标新 runner 未把 COMDAT 断言持久化

**位置**

- `tests/phase4/run_rpm_help_and_dual_target.sh:46-52`
- `tests/phase4/run_rpm_help_and_dual_target.sh:58-64`
- `docs/test_logs/phase_4_rpm_help_and_dual_target_final2.log:10-17`

runner 仅执行 `llvm-readelf -h -s`，所以检查并持久化了 Machine 与
`FUNC WEAK HIDDEN`，没有 `--section-groups`/`-g`。当前两个对象经本审查只读
检查都确有 `[f.c99if]` COMDAT，故不是产品失败；但对象位于禁止上传的 ignored
目录，交付后这部分只能靠叙述。将 `--section-groups` 加入 replay，并要求
`COMDAT group ... [f.c99if]`，可补齐 fallback 的完整结构证据。

### P4-A4：资源状态记录可信，但“根因仍是 Phase 3”超出了证据

**位置**

- `docs/test_logs/phase_4_resource_control_after_user_interrupt.log:3-15`
- `docs/dev_memory/phase_4.md:131-148`
- `docs/test_logs/phase_4_gbs_x86_64_build.log:1,17066-17068`

快照能证明检查当时：可用内存约 19 GiB、无 build process、CPU 约 98% idle，
三次 vmstat 没有持续 swap-in/out；停止后续重任务、改成串行最多 2 workers、
低于 8 GiB 或持续换页停止，是合理控制。

它不能证明 `:15` 的唯一历史根因。时间线是：

- Phase 3 被中断的 `-j20` 日志 mtime 约 12:03；
- Phase 3 低资源终态约 13:12；
- Phase 4 GBS 从 14:11 到 15:23 连续运行 4326 秒、`ninja -j4`；
- 用户中断后的资源快照在 15:35，swap 为 3.9/4.0 GiB。

已有证据说明 Phase 3 曾制造 3.7 GiB swap 残留，但 `nice`/`ionice` 不限制
内存，紧接着的 72 分钟 LLVM `-j4` 也可能加重桌面换出。单次事后快照无法在
两者间归因。建议把文字改为“Phase 3 是已证首次压力源；本次卡顿根因未能从
事后快照唯一确定，Phase 4 GBS 是可能贡献者”，并在今后重任务开始前及运行中
周期记录 MemAvailable/PSI/swap；条件允许时用 cgroup/systemd memory 限额，
而不只依赖优先级和 worker 数。

## 最终判定

**NO-GO。**

当前产品/RPM 实物的人工核验结果倾向正确：GBS build、23 个哈希、payload 到
extracted runtime、driver/cc1 help、ARM/AArch64 weak hidden COMDAT、
resident CSV、诊断 wrapper 修复均未发现语义失败。但 P4-A1 使自动终态门禁
可在核心 provenance/结果损坏时假绿，属于必须闭环的 MAJOR。修复机械校验并用
当前 wrapper 轻量重放、由本原发现方复审后，可重新评估 GO；无需重跑 GBS。

---

# P4-A1/A2/A3/A4 修复后原发现方复审

## 本轮 PROMPT 原文

> 请作为 P4-A1/A2/A3/A4 原发现方做修复后复审，只读，除把本轮完整 prompt+原始反馈追加到 docs/review/raw/phase_4_adversarial_review.md 外不得修改其他文件，不运行 GBS/LLVM 重任务。请实际检查：1) tests/phase4/run_rpm_provenance_check.sh 与 phase_4_rpm_provenance_review_fix.log 是否实际 sha256sum 23 个文件、22+1计数、rpm payload digest→extracted clang/libclang/libLLVM 三项 compare、wrapper exec与脚本SHA；2) 当前 wrapper 串行重放 phase_4_rpm_resident_review_fix（284，console含RPM/wrapper/runner SHA，commands 700/331）与 phase_4_rpm_diagnostics_review_fix（159，console顶层命令和SHA，commands 67）；3) run_rpm_help_and_dual_target.sh 与 phase_4_rpm_help_and_dual_target_review_fix.log 的 ARM/AArch64 Machine、WEAK HIDDEN、COMDAT及8条命令；4) tests/phase4/run_phase4_mechanical_scan.sh 与 phase_4_mechanical_scan_review_fix2.log 是否关闭伪造CSV/缺RPM/开发树clang假绿，TOTAL_FAILURES=0；5) phase_4_resource_attribution_review_fix.log 与 dev_memory 是否不再唯一归因。逐项给 P4-A1..A4 RESOLVED/OPEN，分级和最终 GO/NO-GO。若仍有 BLOCKER/MAJOR请给最小复现。

## 复审约束与方法

本轮未运行 GBS、LLVM build、resident 或 diagnostics，也未修改其他文件。
执行的复核仅包括读取脚本/原始日志/CSV，以及只读的 `sha256sum -c`、
`rpm -qp --dump`、`llvm-readelf`、`file`、`rg`、`awk`、`stat` 和系统状态
查询。本节是原发现方完整反馈。

## P4-A1：RESOLVED

原问题：机械门禁不打开 RPM 实物，只读 PASS marker；CSV 只排除小写
`,fail,`，可被 `error` 状态骗过；当前 wrapper 与旧重放未绑定。

### RPM 实物与 extracted payload

- `tests/phase4/run_rpm_provenance_check.sh:38-43` 从 hash log 取 23 个条目，
  检查 23 个唯一路径、22 个 `/RPMS/`、1 个 `/SRPMS/`，随后从 workspace
  根对全部条目实际执行 `sha256sum -c --quiet`。
- 同脚本 `:48-50` 又独立检查 RPM repo 当前恰有 22 个 binary RPM 和 1 个
  SRPM，缺任一文件都会失败。
- 同脚本 `:16-31,52-57` 用 `rpm -qp --dump` 取得 payload digest，并把
  `/usr/bin/clang-21`、`/usr/lib64/libclang-cpp.so.21.1`、
  `/usr/lib64/libLLVM.so.21.1` 与 extracted 文件实际 SHA-256 比较。
- 同脚本 `:59-60` 要求 wrapper 恰有两条
  `exec "$RPM_CLANG_ROOT/usr/bin/clang"`，并拒绝 developer-tree 或直接
  system clang fallback；`:63-69` 记录 RPM 及四个 runner/wrapper SHA。
- `docs/test_logs/phase_4_rpm_provenance_review_fix.log:5-26` 持久化了上述结果。
  本复审再次独立执行 23 行 `sha256sum -c --quiet`，全部通过，实际 repo
  仍为 22+1。
- 本复审再次查询 RPM payload 与 extracted 实物，三组摘要分别一致：
  - clang-21：
    `bfacd9dca08bab6adf444fd63c8af1af381af693a10c46fd2f0f1e3ccf3d46b1`
  - libclang-cpp：
    `d0b1f512ce8e52c0138d310874d2889a523ac6fea7bb9212419537d0b960d076`
  - libLLVM：
    `1bc6eb039b9520c30281fa96957d1eea34cc962213b5f3551d5556172caa3e0c`

### 当前 wrapper 的 resident/diagnostics 重放

- `docs/test_logs/phase_4_rpm_resident_review_fix_console.log:1-4` 记录完整
  RPM root、target、wrapper、RPM LLVM tools、串行 `timeout 300` 命令，以及
  RPM clang、wrapper、runner SHA；`:5-20` 是 13 表、exit 0、24 秒。
- 当前实物 SHA 与 console 完全相同：
  wrapper =
  `3cf6abcaa795ae697b1061bdd9b8c7f315b56154f9d35a9cd925feb5c9d8b879`，
  resident runner =
  `4d87cf0af9fa3f2d401e5ce17b3a978da62d69869e536f19d891b3ae9ed56c6f`。
- 对新 resident 原始 CSV 重算得到 284 行：280 `pass`、仅
  `targeted_matrix` 的 4 个指定 cell 为 `record`、0 个非法状态。原始
  `commands.log` 恰为 700 行，其中 331 行 wrapper、276 行 `gcc_r6`、
  4 行 RPM `llvm-ar`；没有 developer-tree/system clang。
- `docs/test_logs/phase_4_rpm_diagnostics_review_fix_console.log:1-4` 同样记录
  顶层 RPM 命令和三个 SHA；`:5-9` 为 159/159、exit 0、2 秒。
- diagnostics runner 当前 SHA =
  `82864d83435f92ceb4ba8a1d01448f198aa7e9794140277cb246b6f9dccb8498`，
  与 console 相同。对 `results.csv` 重算为 159 个唯一名称且全部 `PASS`；
  68 条 commands 中 67 条是 RPM wrapper，另 1 条是 `readelf`，没有
  developer-tree/system clang。

### 强化后的机械门禁

- `tests/phase4/run_phase4_mechanical_scan.sh:152-155` 现场执行 provenance
  runner，而非只读取它的 PASS log；缺 RPM、hash 不符、payload/root 不一致
  都会直接失败。
- `:192` 通过临时目录现场重放 help/双目标 runner；`live_help_replay`
  在 `:28-37` 仅清理自己由 `mktemp` 创建并核对前缀的目录。
- `:209-247` 对每表检查精确 header、精确行数、非空唯一 ID、严格状态集合；
  `targeted_matrix` 只允许四个点名 cell 为 `record`，其余必须 `pass`。
  原报告中“44 行 `error` 仍返回 0”的最小反例现在会在
  `table-all-status-pass` 处失败。
- `:248-280` 重算总数 284，要求 commands 恰为 700、wrapper 恰为 331，
  拒绝 developer/system clang，并把当前 wrapper、runner、RPM clang SHA
  与新 console 绑定。
- `:285-331` 从 diagnostics `results.csv` 重算精确 159 个唯一 PASS，
  检查 67 个 wrapper invocation、无 developer/system clang、summary 一致、
  三个 SHA 和顶层 RPM root 命令。
- `docs/test_logs/phase_4_mechanical_scan_review_fix2.log:185-213` 可见 live
  provenance runner 的真实输出，`:271-298` 可见现场 help/双目标重放；
  全日志有 123 个 `CATEGORY`、123 个 `RESULT=PASS`、0 个 FAIL，
  `:670` 为 `TOTAL_FAILURES=0`。

该修复关闭了原报告给出的伪造状态 CSV、缺 RPM、切换 developer-tree clang
三条实际攻击路径。文件系统持有者仍可协同伪造脚本、所有日志和所有 SHA，
但没有外部签名/远程 attestation 的本地门禁都无法抵御该模型；这不属于原
P4-A1 的可操作假绿范围。

**状态：P4-A1 RESOLVED。原 MAJOR 关闭。**

## P4-A2：RESOLVED

原问题是成功 diagnostics console 没有顶层 RPM root，且 resident 运行早于
当前 wrapper 修改，无法把可变 wrapper 字节与结果绑定。

- 新 resident 重放发生在当前 wrapper 固定后，console
  `phase_4_rpm_resident_review_fix_console.log:1-4` 同时记录完整命令和
  RPM clang/wrapper/runner SHA；原始结果重算为 284、commands 为 700/331。
- 新 diagnostics console
  `phase_4_rpm_diagnostics_review_fix_console.log:1-4` 同样记录顶层命令和
  三个 SHA；原始结果重算为 159 个唯一 PASS、commands 为 67 个 wrapper。
- 机械门禁在 `run_phase4_mechanical_scan.sh:264-280,312-331` 将这些 SHA
  与当前文件重新比较，并检查 diagnostics 顶层 RPM root 命令。

**状态：P4-A2 RESOLVED。原 MINOR 关闭。**

## P4-A3：RESOLVED

原问题是 dual-target runner 只保留 `-h -s`，没有持久化 COMDAT group。

- `tests/phase4/run_rpm_help_and_dual_target.sh:53-58,70-75` 现在对 ARM 和
  AArch64 分别记录并执行 `llvm-readelf --section-groups`，要求
  `[f.c99if]` COMDAT，并输出明确 PASS。
- `docs/test_logs/phase_4_rpm_help_and_dual_target_review_fix.log:3-24` 有精确
  8 条命令：2 help、2 compile、2 symbol/header readelf、2 group readelf；
  包含 ARM/AArch64 Machine、两条 `FUNC WEAK HIDDEN f.c99if` 和两条 COMDAT。
- 对 ignored work 目录中的两个对象再次直接 `file`/`llvm-readelf`，实际
  Machine、WEAK HIDDEN 与 COMDAT 均与日志一致。
- 机械门禁 `run_phase4_mechanical_scan.sh:173-192` 不仅检查持久化日志中的
  8 命令/语义，还在临时目录现场重放当前 runner。

**状态：P4-A3 RESOLVED。原 MINOR 关闭。**

## P4-A4：RESOLVED

原问题是单次事后资源快照无法证明 Phase 3 是本次卡顿的唯一根因。

- `docs/test_logs/phase_4_resource_attribution_review_fix.log:3` 明确写为
  `UNIQUE_ROOT_CAUSE=UNDETERMINED_FROM_POST_HOC_SNAPSHOT`。
- `:4-6` 区分“Phase 3 是首次已证压力源”和“Phase 4 4326 秒 `ninja -j4`
  是可能附加贡献者”，并明确 nice/ionice 不限制内存。
- `:7-16` 记录纠正时仍无 build process，并保持“不再跑 LLVM/GBS、未来重任务
  串行最多 2 workers、低于 8 GiB 或持续换页停止”的控制。
- `docs/dev_memory/phase_4.md:166-186` 已采用同一口径，明确“事后单次快照
  无法唯一归因”，没有继续把 Phase 3 写成本次事故的唯一根因。
- 历史 `phase_4_resource_control_after_user_interrupt.log` 被保留，其中
  `HISTORICAL_CAUSE` 记录 Phase 3 已证历史压力，而 corrected log/dev_memory
  明确补上限制和可能贡献者；保留历史不构成当前结论冲突。

**状态：P4-A4 RESOLVED。原 MINOR 关闭。**

## 修复后分级与最终判定

- BLOCKER：0
- MAJOR：0（P4-A1 已关闭）
- MINOR：0（P4-A2、P4-A3、P4-A4 已关闭）
- 新发现：0

**最终结论：GO。**

本原发现方确认：无需重跑 GBS；当前 RPM 实物到 extracted runtime 的来源链、
当前 wrapper 的 284/159 串行重放、双目标 help/Machine/WEAK HIDDEN/COMDAT、
结构化 CSV/commands 防假绿门禁和资源归因均已形成可复核闭环。


===== RAW FILE: docs/review/raw/phase_4_delivery_review.md =====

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
