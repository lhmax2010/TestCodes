# Phase 3 独立审查原始记录

说明：本文件登记审查策略、处置和逐字原始记录。每路 subagent 的 prompt、
首次反馈、复审 prompt、复审反馈均先由该代理直接写入 `docs/review/raw/`，
再机械拼接到本文件末尾；下方摘要不替代原始输出。

## 审查策略

三路代理在实现、定向测试、完整回归、resident 和首次 clean apply 后并行：

1. 规格/代码代理逐项攻击 spec §5、诊断状态 gate、lazy AST 与永久资产；
2. 测试/对抗代理攻击 FileCheck 假绿、mutation 敏感性、证据时序与环境分类；
3. 交付/证据代理攻击 R13、累计 patch、禁传 staging、manifest 与 Git 闭环。

所有 BLOCKER/MAJOR 均由主代理修复，再由原发现方复审；代理原始报告中的
NO-GO 不删除，终态 disposition 追加保留完整因果链。

## BLOCKER/MAJOR 处置

- spec §5 原生资产缺口：新增 integration lit，覆盖 VLA/VM、真实 fortify
  header、跨 TU 地址恒等、divergent non/Thin/full LTO、record、archive、
  原因顺序与 T21；建立“原生 Clang 语义 + 冻结跨工具链 resident”两层映射。
- `-Werror=c99-inline-static -w` lazy gate：诊断 API 限定内建 warning 并
  尊重 `IgnoreAllWarnings`；PCH 永久测试用反序列化 guard 固化。
- 历史 `DiagState`：增加无全局 `-W` 和
  `-Weverything -Wno-everything` 后 pragma 单独启用/恢复的路径。
- FileCheck 尾部假绿：核心/release 使用 `--implicit-check-not`；对抗复审
  又发现 `CHECK-COUNT-2` 的匹配间窗口，改成两个显式 `CHECK + NOT`。
  mutation final3 证明对象间、原因诊断后注入均被拒绝。
- stale patch：全部测试稳定后重新生成累计 patch；终态 SHA-256
  `aa7bfbc23537ad9e6fb61c831b850e6f5af17cfe9af39ab19c89c72dccfe14b8`，
  19 文件 clean apply 与 byte compare 全通过。
- 机械假绿：把误作 no-filename 的 `rg -h` 改为 `rg --no-filename`，
  精确断言完整 suite 的失败集合，并加入语义 token、mutation 与 patch gate。
- Git/manifest/tag/push、禁传 staging 等交付项在 source commit 后由原交付
  代理终审；source commit 前不存在这些对象属于顺序门禁，不冒充已关闭。

## 当前裁定

- 规格/代码终端复审：GO，既有 finding 全部 RESOLVED。
- 测试/对抗终端复审：GO，既有 finding 全部 RESOLVED。
- 交付/证据终审：D3-G1、D3-M1/M2/M3、D3-N1/N2 均由原发现方判为
  `RESOLVED`。终审本身追加 raw 后，按其精确裁决机械重建本 aggregate、
  重生 terminal manifest、执行 final `sha256sum -c` 并提交 evidence
  commit；完成后直接最终 GO，不再追加会制造新自引用的审查。
- `[ENV_BLOCKED] PH3-E1`：完整 suite 仅 8 个 DirectoryWatcher 失败，
  均由宿主 inotify 配额被 VS Code watch 占满导致；不伪报全绿。

## 逐字原始附录

以下内容由 raw 文件按固定顺序机械拼接，字节内容不作改写。


===== RAW FILE: docs/review/raw/phase_3_spec_review.md =====

## Prompt

你是 Phase 3 独立规格/代码审查代理。只做审查，不得修改 llvm/、tests/、patches/ 或其他产品/测试文件；唯一允许写入的文件是 `docs/review/raw/phase_3_spec_review.md`。请完整阅读 `docs/benchmark-full-autonomy-prompt.md`、`docs/design.md`、附件 A `docs/llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final.md`、工单 `docs/llvm_optimize_docs/m1-workorder-v2.md` 中 Phase 3/PR-3 相关条款；审查当前 llvm diff、`patches/Codex-clang-phase3.patch`、6 个 c99-inline-fallback 原生 lit、lazy AST 修复，以及 Phase 3 日志。重点攻击：`hasAnyNonIgnoredDiagnosticState` 对默认 mapping、-Weverything、-w、pragma 历史状态的正确性；TU-final 是否仍保留定义位置语义；默认关闭是否避免 PCH/Modules/Index 反序列化；6 个 lit 是否符合冻结语义且覆盖充分。按 BLOCKER/MAJOR/MINOR/NIT 分级，明确给出 GO/NO-GO；没有问题也要写明验证依据。你必须用 apply_patch 自己创建 raw 文件，并在文件中先原样保存本条完整 prompt（标题 `## Prompt`），再写你自己的未改写原始反馈（标题 `## Raw Feedback`）。最终聊天回复应与文件中的 Raw Feedback 内容一致。不要接受主代理叙述作为证据，只认文件系统和原始日志。

## Raw Feedback

# Phase 3 独立规格/代码审查

结论：**NO-GO**。当前有 1 个 BLOCKER、2 个 MAJOR、1 个 MINOR；须闭环后再复审。

## 发现

### [BLOCKER] PR-3 要求的 spec §5 原生 lit 全量落地未完成

工单 `m1-workorder-v2.md:20` 明确要求“lit 测试套件：spec §5 常驻资产全量落地”，并特别点名 P0 地址恒等、VLA、记录格、annotate/coverage、`_FORTIFY_SOURCE`、C23/-O0、C++。当前 6 个 native lit 共 519 行，只有 58 条实际命令（139 条 `RUN:` 物理行包含续行）。文件系统搜索确认其中没有 VLA/VM、`_FORTIFY_SOURCE` 或 `-flto` 用例；也没有：

- 地址 44 格及跨 TU 的 `&f` 运行时恒等；
- 告警 76 格、VLA 48 格、记录格 4 格；
- R8 全属性、叠加原因固定顺序；
- divergent body 的 non-LTO/ThinLTO/full-LTO；
- T16/T16c 混链及 archive 边界；
- T21 符号扫描与同 TU 名称碰撞。

`phase_3_resident_final_console.log` 的 284/284 能证明工作区外置 runner 仍绿，但不能替代 PR-3 要求随 Clang patch 常驻的原生 lit。`phase_3_mechanical_scan.log` 只检查文件数、物理行数和 6 个文件通过，未建立 spec §5 → native lit 的逐项映射，因此其 `TOTAL_FAILURES=0` 不能证明 PR-3 范围完成。

修复要求：将缺项移植为自包含的 Clang lit（必要时使用 `Inputs/` 下的表驱动 fixture/runner），并提交一份逐行 spec §5 → lit RUN/断言映射；每个冻结矩阵必须能由 native suite 直接发现回归。

### [MAJOR] `-w` 与显式 error mapping 组合仍会破坏 lazy AST

`clang/lib/Basic/Diagnostic.cpp:124-143` 的新门控只在 `Severity <= Warning` 时应用 `IgnoreAllWarnings`。对：

```text
-Werror=c99-inline-static -w
```

显式 group mapping 是 `Error`，所以 `hasAnyNonIgnoredDiagnosticState()` 返回 true，`Sema.cpp:1247-1249` 随即遍历 `TranslationUnitDecl::decls()` 并可能反序列化全部 PCH/Module 声明。但 Clang 正式 severity 规则在 `DiagnosticIDs.cpp:507-518` 明确规定：`-w` 也抑制“由 warning 升级成 error”的诊断；这两个新诊断默认都不是 error。因此门控与真实发射语义不一致。

这不会误发诊断，却会重现本阶段刚修掉的 Index/PCH/Modules lazy-deserialization 回归。现有 PCH lit `c99-inline-fallback.c:25-29` 只覆盖默认关闭，未覆盖该组合。

修复要求：门控的 `-w` 处理与 `getDiagnosticSeverity()` 对 warning-origin error 的规则一致，不能仅比较当前 severity；新增至少一条 PCH lazy 测试，组合 `-Werror=c99-inline-static -w -error-on-deserialized-decl=...`。同时应直接覆盖 `-Weverything` 和“默认关闭 → pragma warning/error → pop”的历史状态。当前 `-Weverything` 分支和遍历全部 `DiagStates` 的设计方向正确，定义位置再用 `isIgnored(…, Loc)` 复核也正确，但缺少这些边界的永久测试。

### [MAJOR] 多个 `CHECK-NOT` 只约束首个正向匹配之前，能产生假绿

`clang/test/CodeGen/c99-inline-fallback.c:36-63` 中 BASE/GNU89/ADDRESS/ATTR/REDECL/CXX 的 `*-NOT: c99if` 都位于该 prefix 的首个正向检查之前。FileCheck 的 NOT 仅作用于相邻正向匹配之间；若错误的 `.c99if` 定义出现在首个正向匹配之后，这些测试仍可能通过。`c99-inline-fallback-release.c:45-47` 的 LATE-ADDRESS 也有同样问题。

例如 ATTR 输出先出现预期 `declare @used_exit`，随后错误地产生 `$used_exit.c99if`/fallback definition，现有 `ATTR-NOT` 已结束检查窗口，测试会假绿。CXX 中错误名称带 `.c99if` 时，宽泛的 `define linkonce_odr` 与 `@_Z4purev` 子串检查也可能同时通过。

修复要求：为每个“全文件不得出现”的 prefix 在最后一个正向检查之后再加尾部 `-NOT`，或改用 `not grep`/独立 FileCheck prefix 保证扫描到 EOF；CXX 应匹配完整符号边界。

### [MINOR] Phase 3 记忆将未执行的 LTO 误写为 native lit 覆盖

`docs/dev_memory/phase_3.md:20` 声称 CodeGen release lit 覆盖 LTO，但 6 个测试中没有任何 `-flto`/ThinLTO/full-LTO RUN。应删除该陈述，或在补齐上述 BLOCKER 后改为指向真实 LTO 用例与日志。测试记录必须区分“外置 resident runner 已覆盖”和“native lit 已覆盖”。

## 已验证为正确或证据充分的部分

- 默认关闭的 lazy AST 修复有效：首次 full suite 的 5 个 PCH/Modules/Index 失败在原始日志中有明确反序列化报错，修复后定向 5/5；新增 PCH 默认关闭 guard 也在 native lit 6/6 中通过。
- `hasAnyNonIgnoredDiagnosticState()` 对默认 ignored mapping 返回 false，对 `-Weverything` 的非用户 mapping 提升为 warning；遍历历史 `DiagStates` 并在发射前按定义 `SourceLocation` 调用 `isIgnored`，能够保留 pragma push/pop 与定义位置语义。
- TU-final 候选复核仍使用定义 `FunctionDecl`，R8/R9 退出不解除 static-state 诊断；C++、GNU89、late extern/redecl 和宏/header 定义位置均有有效定向断言。
- 完整 suite 终态的 8 个失败全部是 `DirectoryWatcherTest`，日志逐项显示 `inotify_add_watch()` 返回 ENOSPC；inventory 记录 VS Code 使用 62,488 个 watch，环境分类证据充分，未发现其与本功能实现相关。
- resident 284/284、诊断 159/159、R6 clean apply/18 文件字节比对日志均存在。当前树在两处纯格式变化后执行 `git apply --check --reverse patches/Codex-clang-phase3.patch` 会在 `Sema.cpp` 与 `Diagnostic.cpp` 失败；这记为交付待闭环，修复上述问题并重生 patch 后必须重新执行 clean-apply 与字节比对，不另列规格缺陷。

## 攻击面覆盖声明

已检查冻结 spec §3.2、§3.4、§3.6、§5、§8，工单 PR-3，当前 LLVM diff 与累计 patch，6 个 native lit，首次/终态 full-suite、定向 lazy 回归、resident、机械扫描和 clean-apply 原始日志；专项攻击了默认 mapping、`-Weverything`、`-w`、pragma 历史状态、定义位置、PCH/Modules/Index lazy AST、FileCheck 假绿以及 spec §5 覆盖映射。未重新运行构建或全量测试。

最终裁决：**NO-GO**。

---

## 终态复审 Prompt

请作为原发现方进行 Phase 3 终态复审，只读，不修改产品代码，不启动构建/全量测试。重点逐项验证你首轮的 BLOCKER/MAJOR 是否关闭：1) docs/phase_3_spec_test_mapping.md 的两层策略是否满足 spec §5，且新 llvm/clang/test/CodeGen/c99-inline-fallback-integration.c 是否原生覆盖 VLA/VM、真实 fortify header、跨 TU 地址恒等、divergent non/Thin/full LTO、record、T16c archive、原因顺序、T21 碰撞；2) Diagnostic.cpp 的 IgnoreAllWarnings 与 PCH 的 -Werror=... -w lazy guard；3) pragma DiagState 历史测试；4) implicit-check-not/尾部窗口；5) patches/Codex-clang-phase3.patch 与 phase_3_patch_clean_apply_review_final.log 的 19 文件 clean apply。检查终态日志 7/7、5/5、159/159、284/284、mutation gate、mechanical final4。把本次“复审 prompt + 原始反馈 + 每个旧 finding 的 RESOLVED/OPEN disposition + 最终 GO/NO-GO”原样追加到 docs/review/raw/phase_3_spec_review.md，并给主代理返回摘要。若仍认为精确 44/48/76 必须全部成为 check-clang 原生用例，请明确引用 prompt/spec 的原文约束并解释为什么不能由原生 Clang 语义层 + 冻结跨工具链 resident 层满足。

补充：机械扫描在你开始后新增 patch clean-apply/19 文件 byte compare/当前 SHA 四项 gate，终态日志现为 docs/test_logs/phase_3_mechanical_scan_final5.log，TOTAL_FAILURES=0；请以 final5 为准。

## 终态复审 Raw Feedback

# Phase 3 原发现方终态复审

结论：**GO**。首轮 1 个 BLOCKER、2 个 MAJOR、1 个 MINOR 均已关闭；本次未发现新的 BLOCKER/MAJOR。

## 旧 finding disposition

### [RESOLVED][BLOCKER] spec §5 永久测试资产

`docs/phase_3_spec_test_mapping.md` 已建立逐类两层映射：

1. 随 cumulative patch 交付、可被 `check-clang` 直接发现的 7 个 Clang 原生 lit；
2. 永久纳入 TestCodes 交付的冻结 resident runner，保留 GCC/Clang、bfd/LLD、混链及精确矩阵排列。

新增 `c99-inline-fallback-integration.c` 经逐条检查，原生执行了：

- VM `sizeof`/`typeof` 的运行期地址 use，以及 fixed `sizeof`/`typeof` 不求值对照；
- `(void)f`、`if (0) &f` 两个 Clang record 形态；
- 真实 `<stdio.h>/<string.h>` 与 `_FORTIFY_SOURCE` header；
- 4 TU 实际链接运行的跨 TU `&f` 地址恒等；
- divergent body 的 non-LTO、ThinLTO、full-LTO 三种实际链接运行；
- Clang archive 提取、LLD 零诊断、单一 weak hidden fallback；
- `weak,visibility,used,section,address-taken` 原因规范序；
- 同 TU `f.c99if` 碰撞响亮失败且无自动 `.1` 后缀。

精确 44/48/76 不必机械复制成 168 条 `check-clang` 用例。评测 Prompt 的不变硬规矩原文是“附件A §5 常驻回归矩阵为每 Phase 出口最小集……其余一律实跑，可直接复用 verification/ 下的现成 runner”，要求的是矩阵不可裁剪且实际执行，并未要求所有跨编译器排列都编码进 LLVM 自身测试。工单 PR-3 的“lit 测试套件：spec §5 常驻资产全量落地”由原生 Clang 语义层覆盖每类风险，再由冻结 resident 层保留跨 GCC/链接器精确排列，既满足永久资产与全量执行，也避免让独立 LLVM `check-clang` 依赖外部 GCC。

终态 resident 原始证据为 13 表 284/284，其中地址 44/44、VLA 48/48、告警 76/76、Release 12/12、record 4/4；T16c 的 GCC/Clang 双向 archive × bfd/LLD 四格实际包含 archive 与 main 两份 fallback，并检查 COMDAT 去重及零 linker diagnostic。该 finding 关闭。

### [RESOLVED][MAJOR] `-Werror=c99-inline-static -w` lazy AST

`Diagnostic.cpp:124-147` 现在把 API 限定为内建 warning，并在任何历史 `DiagState` 的 `IgnoreAllWarnings` 为真时将本门控 severity 置为 ignored；对本功能两个 DefaultIgnore warning，这与正式 `-w` 语义一致。

`PCH/c99-inline-fallback.c:30-33` 已加入：

```text
-Werror=c99-inline-static -w
-error-on-deserialized-decl=pch_c_function
```

终态 7/7 证明该组合没有强制反序列化。原 5 个 Index/Modules/PCH 回归也再次 5/5。该 finding 关闭。

### [RESOLVED][MAJOR] FileCheck 负向窗口

core 与 release lit 对“整个输出不得出现”的旧原名或 `.c99if` 已使用
`--implicit-check-not`，同时保留尾部 `*-NOT`。C++ 检查已收紧为完整
`define linkonce_odr{{.*}} @_Z4purev()`。

`phase_3_filecheck_mutation.log` 对 exclusion IR 尾部注入 `c99if`、对 fallback IR 尾部注入旧 `@pure()`；正常输入均 exit 0，两个 mutation 均 exit 1，`MUTATION_GATE=PASS`。这直接证明原先的尾部假绿窗口已关闭。该 finding 关闭。

### [RESOLVED][MINOR] dev_memory 的 LTO 覆盖描述

`docs/dev_memory/phase_3.md:21-24` 已不再把 release lit 误写为 LTO 覆盖；LTO 明确归属新增 integration lit，并分别列出 non/Thin/full 三种模式。文件数、总行数和 RUN 物理行也已更新为 7、803、232。该 finding 关闭。

## 补充核销

### [RESOLVED] pragma 历史 `DiagState` 与 `-Weverything`

`Sema/c99-inline-fallback-static.c` 新增三条直接入口：

- `-Weverything` 对 DefaultIgnore warning 的启用；
- 无全局 `-Wc99-inline-static`，仅在 pragma push/warning 或 error 后定义，再 pop；
- `-Weverything -Wno-everything` 后仅靠 pragma 历史重新启用。

`historical_warning` 与 `historical_error` 都按定义位置验证，能区分“遍历历史状态”与“只看 TU 末当前状态”的错误实现。终态 7/7 与 diagnostics 159/159 均通过。

### [RESOLVED] cumulative patch 与 19 文件 clean apply

当前 `patches/Codex-clang-phase3.patch` SHA-256 为
`6ba7d3b0503779bb89fb73fea44bf9c41b81101ba326abe3167abf931ab67371`，包含 18 个 diff；第 19 个比较文件是已属于 R6 基线、因此不出现在增量 diff 中的 `clang/lib/Driver/ToolChains/Clang.cpp`。

`phase_3_patch_clean_apply_review_final.log` 记录：

- `PHASE3_R6_CLEAN_APPLY_CHECK=PASS`
- `PHASE3_STATE_BYTE_COMPARE=PASS`
- `PHASE3_FILE_COUNT=19`
- 与当前 patch 相同的 SHA

本次只读执行当前树的 `git apply --check --reverse` 返回 0，`git diff --check` 返回 0；patch 晚于全部产品/测试文件，clean-apply 日志又晚于 patch。`phase_3_mechanical_scan_final5.log` 新增 clean-apply、byte compare、19 文件和当前 SHA 四项 gate，均 PASS，最终 `TOTAL_FAILURES=0`。交付待闭环项关闭。

## 终态证据核对

- 原生 lit：7/7；
- 原 5 个 lazy 回归：5/5；
- diagnostics：159/159；
- resident：13 表 284/284；
- FileCheck mutation：两处预期失败，gate PASS；
- mechanical final5：全部检查通过，`TOTAL_FAILURES=0`；
- cumulative R6 patch：19 文件 clean apply/byte compare PASS，SHA 与当前文件一致。

完整 47,751 项 suite 中仍只有 8 个 `DirectoryWatcherTest` 因宿主 inotify watch 被 VS Code 占满而失败；该项已有独立 ENOSPC 与 watch inventory 证据，不是本功能产品回归，不影响本次规格放行。

## 非阻断性备注

[NIT] `hasAnyNonIgnoredDiagnosticState` 是 public API，文档写成任意内建 warning，但当前 `-w` 快路径只对本功能两个默认非 error warning 保证精确。若未来复用于 `Warning + DefaultError` 诊断，应恢复与 `getDiagnosticSeverity()` 相同的 `isDefaultMappingAsError` 分支，或把 API 文档/断言进一步限定为默认非 error warning。当前仅有两个 DefaultIgnore 调用点，不影响本 Phase。

最终裁决：**GO，可进入 Phase 4**。

---

## 终端 test-only delta 确认 Prompt

请做一次终端 test-only delta 只读确认，不启动构建：你 GO 后对抗复审要求 C23 PURE、ADDRESS-OBJECTS、REASON-ALL 加全窗口负向；修复中 mutation 暴露 CHECK-COUNT-2 中间窗口并改成两个显式 CHECK+NOT。核对最终 llvm 两个 CodeGen test、mutation final3、lit final2 7/7、patch SHA aa7bfbc23537ad9e6fb61c831b850e6f5af17cfe9af39ab19c89c72dccfe14b8、clean_apply_review_final2 19 cmp、mechanical final6。确认该 delta 不重开你已关闭的规格 findings，给最终 GO/NO-GO，并将 prompt+原始反馈追加到 docs/review/raw/phase_3_spec_review.md。

## 终端 test-only delta 原始反馈

# Phase 3 终端 test-only delta 确认

结论：**GO**。本次 delta 只收紧测试断言和证据映射，不改变产品实现；未重开此前已关闭的任何规格 finding。

## 逐项确认

### [RESOLVED] C23 PURE 全窗口负向

`clang/test/CodeGen/c99-inline-fallback.c:22-24` 的 C23 RUN 现与 C11 一样使用：

```text
--implicit-check-not='@pure('
```

旧原名无论出现在首个正向匹配之前、匹配之间或尾部都会失败，首轮 FileCheck 窗口问题没有复活。

### [RESOLVED] ADDRESS-OBJECTS 的 COUNT 中间窗口

`c99-inline-fallback-integration.c:57-59` 对整个 `llvm-nm` 流使用
`--implicit-check-not=f.c99if`。检查体不再使用单条
`ADDRESS-OBJECTS-COUNT-2`，而是在 `:118-121` 写成：

```text
ADDRESS-OBJECTS: U f
ADDRESS-OBJECTS-NOT: f.c99if
ADDRESS-OBJECTS: U f
ADDRESS-OBJECTS-NOT: f.c99if
```

因此两个预期 UND 之间的区域和第二个 UND 后的尾部都有显式 NOT，全流 implicit-NOT 又覆盖首部及所有间隙。

`phase_3_filecheck_mutation_final3.log` 将 `W f.c99if` 精确插到第一个和第二个 `U f` 之间；正常输入 exit 0、变异输入 exit 1，证明此前 `CHECK-COUNT-2` 的中间窗口已被关闭。

### [RESOLVED] REASON-ALL 全窗口负向

integration 的 REASON-ALL RUN 现带 `--implicit-check-not=c99if`，不仅精确匹配
`weak,visibility,used,section,address-taken`，还保证诊断输出任意位置都不能泄漏 fallback 符号。

mutation final3 在预期原因诊断后注入 `W f.c99if`，正常输入 exit 0、变异输入 exit 1。日志最终为：

```text
ADDRESS_GOOD_EXIT=0
ADDRESS_MUTATION_EXIT=1
REASON_GOOD_EXIT=0
REASON_MUTATION_EXIT=1
MUTATION_GATE=PASS
```

### [RESOLVED] 终态测试与累计 patch

- `phase_3_lit_review_fix_final2.log`：7/7；
- 当前 cumulative patch SHA-256：
  `aa7bfbc23537ad9e6fb61c831b850e6f5af17cfe9af39ab19c89c72dccfe14b8`；
- `phase_3_patch_clean_apply_review_final2.log`：
  clean apply PASS、byte compare PASS、19 文件、SHA 与当前 patch 一致；
- `phase_3_mechanical_scan_final6.log`：
  mutation final3、lit final2、clean apply、19 文件及当前 SHA gate 均 PASS，
  `TOTAL_FAILURES=0`；
- 本次只读 `git apply --check --reverse` 返回 0，`git diff --check` 返回 0。

两个 CodeGen test 的修改时间早于 mutation final3 和 lit final2；patch 晚于测试，clean-apply final2 晚于 patch，mechanical final6 最后执行，证据时序闭合。

## 既有 finding 状态

- spec §5 两层永久资产：保持 **RESOLVED**；
- `-Werror=c99-inline-static -w` lazy AST：保持 **RESOLVED**；
- pragma 历史 `DiagState`：保持 **RESOLVED**；
- FileCheck 全窗口：在本 delta 进一步加固后保持 **RESOLVED**；
- 19 文件 cumulative patch：已由 final2 重新闭环，保持 **RESOLVED**；
- public API 适用范围 NIT：状态不变，仍不阻断当前两个 DefaultIgnore 调用点。

最终裁决：**GO，可进入 Phase 4**。


===== RAW FILE: docs/review/raw/phase_3_adversarial_review.md =====

# Phase 3 独立测试/对抗审查

## Prompt

你是 Phase 3 独立测试/对抗审查代理。只做审查，不得修改 llvm/、tests/、patches/ 或其他产品/测试文件；唯一允许写入的文件是 `docs/review/raw/phase_3_adversarial_review.md`。请完整阅读 `docs/benchmark-full-autonomy-prompt.md`、附件 A §3/§5、工单 Phase 3/PR-3；逐条审查当前 6 个 Clang 原生 lit 文件、Phase 3 diagnostics/resident/mechanical logs、第一次和最终全量 check-clang 日志、5 个 lazy-deserialization 回归修复证据、inotify inventory/复跑日志。主动寻找假绿：verify prefix/expected-location 是否宽松，FileCheck 是否只匹配无关输出，RUN 组合是否遗漏 frozen R1-R13/D1-D2/PCH/C++/GNU89/优化/LTO，clean build 工具是否陈旧；验证 8 个 DirectoryWatcherTest 是否确实且仅是环境问题，不能把任何产品失败误标 ENV。按 BLOCKER/MAJOR/MINOR/NIT 分级，明确 GO/NO-GO 及必须补的测试。你必须用 apply_patch 自己创建 `docs/review/raw/phase_3_adversarial_review.md`，文件中先原样保存本条完整 prompt（`## Prompt`），再写未改写的原始反馈（`## Raw Feedback`）。最终聊天回复应与 Raw Feedback 一致。只认文件系统与原始日志。

## Raw Feedback

结论：**NO-GO**。未发现仍存活的产品失败被误标为环境问题；159/159 diagnostics、284/284 resident、原 5 个 lazy-deserialization 回归的 5/5 定向复测以及最终全量测试中非 DirectoryWatcher 部分都有可信原始证据。但当前原生 lit 套件存在三类 MAJOR 假绿/漏测，且当前累计 patch 已晚于 clean-apply 证据发生变化。在这些 MAJOR 闭环并重跑定向 lit 前，不能进入 Phase 4。

### [MAJOR] M1：PR-3 要求的 §5 常驻资产没有“全量落地”为 Clang 原生 lit

文件系统中的 6 个原生测试共 519 行、139 个带 `RUN:` 前缀的物理行，但按续行合并后只有约 58 条逻辑命令，其中还包含 `split-file`、`rm`、`cmp` 等准备/比较命令。当前原生 lit 中完全找不到 VLA/VM `sizeof`/`typeof`、GCC/Clang 记录格、真实 `_FORTIFY_SOURCE` header 集成、divergent body 的 non-LTO/ThinLTO/full-LTO、T16/T16c 混链/归档边界、44 格地址运行时恒等、76 格 warning 矩阵或叠加原因规范序的原生用例。`c99-inline-fallback-release.c` 也没有任何 LTO RUN，和 dev_memory 所称该原生文件覆盖 “LTO” 不符。

外部 `tests/resident/run_phase_matrix.sh` 确实补足了这些语义，并且本轮 13 张表 284/284 的原始命令、断言轨迹和 CSV 能互相印证；这证明当前产品在本环境通过矩阵，却不能证明工单明确要求的 “PR-3 lit 测试套件：spec §5 常驻资产全量落地” 已完成。该 resident runner 在 Phase 1 已提交，也没有被 6 个 Clang lit 测试调用；换一棵只应用 `Codex-clang-phase3.patch` 的 LLVM 树运行 `check-clang`，上述关键矩阵不会执行。

必须补：

1. 至少把 PR-3 点名的 P0 地址恒等、VLA 运行期/固定不求值行、记录格、annotate/coverage、真实 fortify、C23、C++、优化 parity、non/Thin/full LTO 和 T16c 负向分别变成可由 Clang lit 发现并执行的永久资产；若为控制单测耗时而由 lit 调用辅助脚本，脚本必须随 LLVM patch 交付且可在独立 build tree 运行，不能依赖 workspace 外围路径。
2. 给出 §5 行到具体 lit RUN/check-prefix 的映射；不能用“文件行数 ≥500”或“物理 RUN 行数 ≥130”代替语义映射。
3. 修正 dev_memory 中 515 行/138 RUN 及“release lit 覆盖 LTO”的失实计数/描述。

### [MAJOR] M2：CodeGen FileCheck 的负向断言作用域过窄，可让错误 `.c99if` 或旧原名在检查窗口外存活

多个 `*-NOT` 只约束“上一条正匹配到下一条正匹配”之间，而没有约束整个 IR：

- `c99-inline-fallback.c` 的 `ADDRESS-NOT: address_exit.c99if` 只检查到 `@materialized` 之前；错误 fallback 若在该 global 或 call 之后生成，测试仍可通过。
- 同文件的 `ATTR-NOT: c99if`、`REDECL-NOT: c99if`、`GNU89-NOT: pure.c99if`、`CXX-NOT: c99if` 都只覆盖首个正匹配之前；额外 fallback 放在后续定义/声明之后不会失败。
- `PURE-NOT` 只禁止一种 `define available_externally` 拼法，且位于后段；没有全局禁止残留 `@pure(` 引用/定义。
- `c99-inline-fallback-release.c` 的 `LATE-ADDRESS-NOT: c99if` 同样只检查到 `@late_pointer` 前；`RECURSIVE-NOT`、`MUTUAL-NOT`、`ANNOTATE-NOT`、`COVERAGE-NOT` 也没有覆盖正匹配前可能存在的旧原名定义/引用。

因此当前 6/6 只能证明期望片段存在，不能证明 exclusion/no-op 路径没有额外生成 fallback，也不能完整证明 Release 收尾无旧名复活。

必须补：对所有应“全局不存在”的前缀使用 `FileCheck --implicit-check-not=...`，或在输入首尾布置有界 `CHECK-NOT`；对纯 fallback 路径同时全局禁止未加 `.c99if` 的原函数定义、声明和 call（避免只禁止某一种 linkage 文本）。修复后至少做 mutation-style 自证：人为向检查输入尾部附加一个错误 `.c99if`/旧原名行，FileCheck 必须失败。

### [MAJOR] M3：lazy-deserialization 修复的关键“历史 DiagState”分支没有原生回归

产品修复新增 `DiagnosticsEngine::hasAnyNonIgnoredDiagnosticState`，其设计要点是：默认关闭的 warning 若只在文件中间被
`#pragma clang diagnostic warning "-Wc99-inline-static"` 启用、随后 pop，TU 末仍必须知道“历史上启用过”，否则会直接返回并漏诊断。

现有 `TEST_PRAGMA_ORDER` 的命令行使用 `-Werror=c99-inline-static`，目标 warning 从一开始就全局启用；其中 pragma 改的是无关的 `-Wunused-variable`。它无法区分“遍历所有历史 DiagState”和“只看当前/命令行状态”的错误实现。location 测试只覆盖全局启用后局部 ignore，PCH lazy 测试只覆盖始终默认关闭，也都没有命中该分支。

必须补：

1. 不带任何命令行 `-Wc99-inline-static`，在 pragma push/warning 与 pop 之间定义 mutable 和 immutable C99 inline，验证两者按 D2 分别发 error-capable/warning-only 诊断，pop 后定义不发。
2. 最好增加 PCH/lazy 组合：默认关闭且无目标 pragma 时不反序列化；历史上确实启用目标 warning 时不能因 lazy gate 漏掉应报诊断。
3. 覆盖 `-Wno-everything` 后 pragma 单独启用目标组，避免 gate 只按默认 severity 推断。

### [MAJOR] M4：当前 clean-apply/字节一致证据已经不对应当前树

`patches/Codex-clang-phase3.patch` 和 `phase_3_patch_clean_apply_final.log` 的时间分别为 13:18:13、13:18:23；当前 `clang/lib/Basic/Diagnostic.cpp` 与 `clang/lib/Sema/Sema.cpp` 的 mtime 为 13:23:22。实际 diff 显示后续是格式调整，但 P1/R13 只认字节实况，旧日志中的 18 文件 `cmp` 已不能证明当前树等于当前 patch。

必须补：所有 review 修复完成后重新导出累计 patch，在干净 R6 worktree 重新执行 `git apply --check`、实际 apply、`git diff --check` 和全文件 `cmp`；随后重跑受修改影响的原生 lit。不要仅更新 patch 哈希而复用旧 clean-apply 日志。

### [MINOR] m1：机械扫描的 lit 规模门禁会制造虚假覆盖感

`native-run-lines-at-least-130` 统计带 `RUN:` 的续行，139 个物理行实际约为 58 条逻辑命令；它与覆盖面没有单调关系。`full-suite-only-eight-directory-watcher-failures` 只数 8 行 DirectoryWatcher 名称，没有同时断言最终 `Failed: 8`、失败集合无其他名称及关键 5 个旧失败不在失败集合。原始最终日志人工核对是正确的，但机械 gate 本身不充分。

建议改为：统计逻辑 RUN、检查必需语义 token/映射表，并解析 `Failed Tests` 块后做集合相等比较；同时断言 summary 的 `Failed: 8`。

### [MINOR] m2：最终低资源全量日志缺少实际命令与退出码封套

`phase_3_check_clang_final_low_resource.log` 从 llvm-lit note 开始、以 8 failures summary 结束，没有记录启动命令、`nice`/`ionice`/`-j4` 参数或 `LLVM_LIT_EXIT=1`。dev_memory 的资源控制叙述合理，且日志中的 `4 workers` 与 47,751 总数能旁证，但 R13 证据最好把命令和退出码写入同一原始日志或不可变 companion log。

### [NIT] n1：当前 directed lit 日志略早于 release 测试的纯空白修复

`phase_3_lit_final9.log` 为 13:15:28，`c99-inline-fallback-release.c` 为 13:17:44；失败历史表明后者只是删除 EOF 多余空行，不改变测试语义。它不是产品风险，但下一轮修复 M1-M3 后应以当前文件重跑并让终态日志晚于全部测试文件。

### 通过项与 ENV 裁决

- Sema `-verify` 的 expected diagnostic 均贴在定义行，unexpected diagnostic 会导致 verify 失败；header/macro location 用例还精确检查文件、行、列及 macro expansion note。未发现 verify prefix 错绑或 expected-location 过宽。
- diagnostics 结果为 159/159；resident CSV 为 284 个语义单元零 fail，其中 targeted 的 4 行明确标为 frozen `record`，没有冒充 pass。命令日志与断言轨迹不是只写 summary。
- 第一次全量 `check-clang` 的 5 个产品失败有明确原文：三个 Index 报 `NestedVar1`/`TopVar was deserialized`，另有 Modules 与 PCH lazy AST 失败；修复后 5/5 定向通过，最终全量失败集合中也不再出现它们。未把这 5 项误标 ENV。
- 最终全量 47,751 项中失败项恰好是 8 个 `DirectoryWatcherTest`。所有失败都在第一次 `inotify_add_watch()` 返回 `ENOSPC`；独立 gtest 8/8 同因复现。inventory 记录 `max_user_watches=65536`，两个 VS Code 进程分别占 62,488 和 2,512 个 watch，仅两者已达 65,000；当前 patch/diff 没有触及 DirectoryWatcher。sudo 提升限制因需要密码失败并保留原文。因此 **PH3-E1 判为真实环境阻塞成立**，没有证据表明其中混有本功能的产品失败。
- 修复后的 clang、c-index-test、AllClangUnitTests 在最终定向/全量测试前已重建；在上述后续纯格式变化之前，没有发现陈旧二进制导致 5/5 或 47,751 结果失真。

放行条件：M1-M4 全部闭环，M2/M3 新增测试先做至少一次失败自证再在修复实现上通过，重新生成 clean-apply 证据，并用最多 4 workers 重跑 6 个（扩展后应更多）原生 lit。无需为已充分证明的 8 个 DirectoryWatcher 环境项再次跑全量 47,751；保留 `[ENV_BLOCKED] PH3-E1` 即可。

## 终态对抗复审 1

### Prompt

请作为原发现方进行 Phase 3 终态对抗复审，只读，不修改产品代码，不启动构建/全量测试。复验首轮发现：原生资产缺口、FileCheck 尾部假绿、历史 DiagState、stale patch/evidence。重点检查新 integration lit、--implicit-check-not、docs/test_logs/phase_3_filecheck_mutation.log 的两类注入必须失败、PCH -Werror=... -w lazy guard、docs/phase_3_spec_test_mapping.md 两层映射、7/7 + 5/5 + 159/159 + 284/284、mechanical final4、19 文件 clean apply 与补丁 SHA。尝试从现有文件证据找假绿或未闭环项，但不要运行重任务。把本次“复审 prompt + 原始反馈 + 每个旧 finding 的 RESOLVED/OPEN disposition + 最终 GO/NO-GO”原样追加到 docs/review/raw/phase_3_adversarial_review.md，并向主代理返回摘要。

### Raw Feedback

结论：**NO-GO**。首轮 M1、M3、M4 已闭环，M2 的主要修复和 mutation 自证有效，但仍有三个未加全窗口负向约束的入口，其中两个可直接形成 exclusion 路径假绿。需完成这个残余 MAJOR、重跑 7 个定向 lit 并再次生成 patch/clean-apply 证据后才能 GO。无需重跑 47,751 项全量 suite。

#### 首轮 finding disposition

| 首轮 finding | 终态裁定 | 复验证据 |
|---|---|---|
| **M1：PR-3 原生资产缺口** | **RESOLVED** | 新增 `CodeGen/c99-inline-fallback-integration.c`，自包含覆盖 VLA/VM 四形态、Clang 两条 record、真实 system fortify headers、4 TU P0 地址恒等运行、non/Thin/full LTO divergent、archive/LLD、原因顺序和碰撞。`docs/phase_3_spec_test_mapping.md` 明确区分可由 `check-clang` 发现的 Clang 原生层与保留 GCC/混链全排列的 resident 层，不再用物理行数冒充全矩阵。终态原生 7/7，resident 284/284。该两层安排避免让独立 LLVM build 强依赖外部 GCC，覆盖与可移植性取舍有清楚留痕。 |
| **M2：FileCheck 尾部假绿** | **OPEN / MAJOR（范围已显著缩小）** | core C11 和 release 的旧入口已改用 `--implicit-check-not`；`phase_3_filecheck_mutation.log` 的 address 尾部注入 `c99if`、pure 尾部注入 `declare @pure()` 均为非零，且 good 输入均为 0，`MUTATION_GATE=PASS`，这部分真实有效。但仍有三个遗漏，详见下节。 |
| **M3：历史 DiagState 未覆盖** | **RESOLVED** | `TEST_PRAGMA_HISTORY` 在无全局 `-W` 以及 `-Weverything -Wno-everything` 两个入口中，于 pragma warning/error 后 pop，仍在 TU 末准确命中；`TEST_WEVERYTHING` 单独覆盖全开。PCH lit 新增 `-Werror=c99-inline-static -w -error-on-deserialized-decl=pch_c_function`；实现也将 `IgnoreAllWarnings` 无条件置为 ignored，并限制 API 只接受内建 warning。相关源码在 `phase_3_build_after_review_fix1.log` 9/9 重建后，原生 7/7 和 lazy 历史回归 5/5 均通过。 |
| **M4：patch/clean-apply 证据陈旧** | **RESOLVED（若修复下述残余项则会再次失效，必须重生）** | 当前 patch 晚于全部 19 个相关源码/测试文件；SHA-256 为 `6ba7d3b0503779bb89fb73fea44bf9c41b81101ba326abe3167abf931ab67371`，58,490 bytes。`phase_3_patch_clean_apply_review_final.log` 记录 R6 sequence、clean apply PASS、19 文件 byte compare PASS；本次只读执行当前树的 reverse apply-check 也为 0，证明 patch 与当前树可逆一致。 |
| **m1：机械门禁制造虚假覆盖感** | **RESOLVED（保留一项非阻塞改进）** | `rg -h` 已改为 `rg --no-filename`；full-suite gate 现在同时断言失败列表总数=8、DirectoryWatcher=8、summary `Failed: 8`。final5 为 `TOTAL_FAILURES=0`，并新增当前 patch clean-apply、19 文件 byte compare、文件数和实时 SHA 四项交付 gate。物理 `RUN:` 行数门禁仍不是语义证明，但现在有两层 spec 映射和 VLA/fortify/LTO/archive/reason/collision 等独立 token gate，因此该计数仅为补充，不再承担覆盖结论。 |
| **m2：低资源全量日志缺命令/退出码封套** | **OPEN / MINOR（不阻塞 Phase 3）** | `phase_3_check_clang_final_low_resource.log` 仍只含 llvm-lit 输出，没有同文件命令行或 exit sidecar。47,751 总数、4 workers、失败集合和汇总可信，但 manifest/dev_memory 必须继续准确标明命令与非零终态，不能将其描述为全绿。为补这一证据不应再次冒险运行全量 suite。 |
| **n1：directed lit 日志早于测试字节** | **RESOLVED** | 当前 7 个测试文件最后 mtime 为 13:32:52，`phase_3_lit_review_fix_final1.log` 为 13:33:23，明确晚于全部测试文件并记录 7/7。 |

#### [MAJOR] M2-R1：三个新/遗留 FileCheck 入口仍可在窗口外假绿

1. core 的 C23 RUN（`c99-inline-fallback.c:22-24`）复用 `PURE` prefix，却是唯一没有 `--implicit-check-not='@pure('` 的 PURE 入口。若 C23 专属路径同时生成预期 `pure.c99if` 和尾部旧 `declare/call @pure()`，现有正匹配与局部 `PURE-NOT` 仍可通过。
2. integration 的 `ADDRESS-OBJECTS` pipeline 没有 `--implicit-check-not=f.c99if`。`ADDRESS-OBJECTS-NOT` 只从第二个 `U f` 匹配之后生效；两个对象拼接输出时，第一个对象中位于第二个 `U f` 之前的错误 `f.c99if` 可逃逸。这正是首轮指出的跨对象窗口问题。
3. integration 的 `REASON-ALL` 只精确匹配 exclusion 原因文本，没有全局禁止 `.c99if`。实现若“正确打印 excluded 原因但仍错误提交 fallback”，该原生用例会通过。resident 的单原因用例能降低产品风险，但不能让此条叠加原因原生测试摆脱假绿。

精确关闭条件：

- C23 PURE pipeline 增加和 C11 相同的 `--implicit-check-not='@pure('`；
- `ADDRESS-OBJECTS` 增加全局 `--implicit-check-not=f.c99if`；
- `REASON-ALL` 增加全局 `--implicit-check-not=c99if`；
- mutation gate 至少再覆盖一个“第一对象错误 fallback 位于第二个 `U f` 之前”或“原因诊断之后错误 fallback”的输入，证明上述窗口实际被关闭；
- 用最多 4 workers 重跑 7 个定向 lit，更新 mechanical 终态；随后重导累计 patch并重做 19 文件 clean apply/byte compare，因为任何测试文件修改都会让当前 M4 证据再次陈旧。

#### 其余终态证据

- `phase_3_lit_review_fix_final1.log`：7/7，4 workers；
- `phase_3_check_clang_regressions_review_final.log`：Index 三项、Modules、PCH 共 5/5；
- `phase_3_diagnostics_review_final/summary.txt`：159/159；
- `phase_3_resident_review_final/summary.txt`：13 表共 284/284；
- `phase_3_mechanical_scan_final5.log`：全部语义/集合/patch 交付 gate PASS，`TOTAL_FAILURES=0`；
- 8 个 DirectoryWatcher 仍有完整 ENOSPC/inotify/VS Code watch 配额证据，ENV 裁决不变；
- review 后产品源码先完成 9-action 增量重建，再执行 7/7、159/159、284/284 和 5/5，没有发现陈旧 clang/c-index-test。

最终裁决：**NO-GO**，仅因 M2-R1 残余 MAJOR。关闭该项并刷新受影响证据后，可由本原发现方做一次轻量只读复核；不要求重跑完整全量 suite。

## 终态对抗复审 2

### Prompt

请对你终态复审 1 唯一开放的 M2-R1 做原发现方轻量复核，只读，不启动构建。修复点：core C23 PURE 已加 --implicit-check-not='@pure('；ADDRESS-OBJECTS 已加 implicit-not，并因 mutation 暴露 CHECK-COUNT-2 中间窗口而进一步拆成两个显式 CHECK、二者之间 NOT；REASON-ALL 已加 implicit-not。docs/test_logs/phase_3_filecheck_mutation_final3.log 正常两项 exit0、对象间/原因后注入两项 exit1、gate PASS；phase_3_lit_review_fix_final2.log 7/7；patch SHA aa7bfbc...fe14b8，phase_3_patch_clean_apply_review_final2.log 19 文件 clean apply/byte compare PASS；mechanical final6 TOTAL_FAILURES=0。请逐项给 RESOLVED/OPEN 与最终 GO/NO-GO，把本轮 prompt + 原始反馈追加到 docs/review/raw/phase_3_adversarial_review.md 后返回摘要。

### Raw Feedback

结论：**GO**。终态复审 1 唯一开放的 M2-R1 已全部关闭；未发现新的 BLOCKER/MAJOR。此前记录的低资源全量日志缺命令/exit sidecar 仍是已知 MINOR，但其测试结果和 ENV 分类不受影响，不阻塞 Phase 3。

#### M2-R1 逐项 disposition

| 残余项 | 裁定 | 文件系统证据 |
|---|---|---|
| C23 PURE 缺全局旧名约束 | **RESOLVED** | `c99-inline-fallback.c` 的 C23 pipeline 现与 C11 一致，使用 `FileCheck --check-prefix=PURE --implicit-check-not='@pure('`；C23 专属路径若在任何位置遗留原名定义、声明或 call 都会失败。 |
| `ADDRESS-OBJECTS` 跨对象窗口 | **RESOLVED** | pipeline 已增加全局 `--implicit-check-not=f.c99if`；检查从 `COUNT-2` 改为两个显式 `ADDRESS-OBJECTS: U f`，二者之间及尾部均有 `ADDRESS-OBJECTS-NOT: f.c99if`。`phase_3_filecheck_mutation_final3.log` 在第一个 `U f` 与第二个 `U f` 之间注入 `W f.c99if`，检查明确非零；正常双对象输入 exit 0。该 mutation 还实证发现并消除了 `CHECK-COUNT-2` 的中间窗口，不是只改文本。 |
| `REASON-ALL` 只检查诊断、不禁止错误 fallback | **RESOLVED** | pipeline 已增加全局 `--implicit-check-not=c99if`。mutation final3 在正确原因诊断后注入 `W f.c99if`，检查明确非零；正常原因输出 exit 0。 |
| M2-R1 总项 | **RESOLVED** | final3 记录 `ADDRESS_GOOD_EXIT=0`、`ADDRESS_MUTATION_EXIT=1`、`REASON_GOOD_EXIT=0`、`REASON_MUTATION_EXIT=1`、`MUTATION_GATE=PASS`。 |

#### 刷新证据 disposition

- **RESOLVED**：`phase_3_lit_review_fix_final2.log` 晚于两份修改后的测试文件，7/7、4 workers。
- **RESOLVED**：累计 patch 已再次重生，当前 SHA-256 为
  `aa7bfbc23537ad9e6fb61c831b850e6f5af17cfe9af39ab19c89c72dccfe14b8`，
  与 `sha256sum` 实况逐字节一致。
- **RESOLVED**：`phase_3_patch_clean_apply_review_final2.log` 记录 R6
  clean apply PASS、19 文件 byte compare PASS、当前 SHA 和 58,660 bytes；
  patch 晚于测试修改，clean-apply 日志晚于 patch。本次只读 reverse
  apply-check exit 0，`git diff --check` exit 0。
- **RESOLVED**：`phase_3_mechanical_scan_final6.log` 已指向 final2 lit、
  final3 mutation、final2 clean-apply，并实时校验 patch SHA；最终
  `TOTAL_FAILURES=0`。

#### 最终证据集合

- 原生 lit：7/7；
- 原 5 个 lazy-deserialization 产品回归：5/5；
- diagnostics：159/159；
- resident：284/284；
- FileCheck mutation：两个正常输入 0、两个针对性注入 1；
- 累计 patch：19 文件 clean apply/byte compare PASS；
- 全量 suite：47,751 项，非产品相关的 8 个 DirectoryWatcher ENOSPC
  维持 `[ENV_BLOCKED] PH3-E1`，没有新增产品失败证据。

最终裁决：**GO**。Phase 3 对抗/测试 gate 可关闭。后续 manifest、commit、
tag、push 和交付聚合仍由主代理及交付审查 gate 按既定纪律收口；本结论不替代
那些流程项。


===== RAW FILE: docs/review/raw/phase_3_delivery_review.md =====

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
