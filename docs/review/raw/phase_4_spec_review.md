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
