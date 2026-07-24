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
