# Phase 2 独立审查原始记录

说明：本文件登记审查策略、逐字原始记录和主代理处置。为避免多轮长报告在
编辑时被改写，每路逐字 prompt/反馈先保存在 `docs/review/raw/`，收口时再
机械拼接为本文件末尾的逐字附录；下方处置只作索引，不替代原始输出。

## 规格/代码审查 Prompt 原文

```text
你现在担任 Phase 2 独立规格/代码审查 subagent。只读，不修改任何文件。工作区 /home/toolchain/development/AI_Comparision/Codex_Workspace。请完整对照 docs/llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final-r7.md §3.2(R6/R7a/R7b)、§3.7 PCH、§8 与 docs/llvm_optimize_docs/m1-workorder-v2.md PR-2，审查 llvm/ 当前 Phase 2 diff，重点攻击：TU-final R5 复核/T3b、GNUInlineAttr redecls、local static/thread mutable、internal-linkage mutable/immutable、string literal/internal function、R8/R9 退出仍告警、C++/GNU89 静默、诊断位置与 -Werror/-Wno-error、PCH 生成和消费守卫。特别判断 R7a 在 -Werror=c99-inline-static 下升级是否与 D2 冲突。输出可原样归档的中文报告，逐项 [BLOCKER]/[MAJOR]/[MINOR]/[INFO]，给文件:行号、反例/复现命令和修复建议；零发现也须列攻击面覆盖声明与 GO/NO-GO。不要写文件。
```

## 测试有效性/对抗审查 Prompt 原文

```text
你现在担任 Phase 2 独立测试有效性/对抗审查 subagent。只读，不修改文件。工作区 /home/toolchain/development/AI_Comparision/Codex_Workspace。审查 tests/diagnostics/run_phase2_diagnostics.sh、docs/test_logs/phase_2_diagnostics_final1/final2/final3、docs/test_logs/phase_2_resident、phase_2_build.log、phase_2_patch_clean_apply.log 与 llvm/ 当前 diff。攻击测试假绿和遗漏：数组/typedef const、local static const、thread_local、同函数两类状态、多个函数计数、宏/header 位置、pragma mapping、全局 -Werror 与 -Werror= 升降、R8+R9、unreferenced、late extern、PCH 生成/消费及输出残留、C++ 三选项、GNU attr/redecl 顺序、诊断副作用和 284 resident 真实性。输出可原样归档的中文报告，逐项 [BLOCKER]/[MAJOR]/[MINOR]/[INFO]，给路径行号、反例/命令、修复建议；零发现也要覆盖声明和 GO/NO-GO。不要写文件。
```

## 交付/证据审查 Prompt 原文

```text
你现在担任 Phase 2 独立交付/证据审查 subagent。只读，不修改文件。工作区 /home/toolchain/development/AI_Comparision/Codex_Workspace。对照 docs/benchmark-full-autonomy-prompt.md、docs/design.md Phase 2、m1-workorder-v2 PR-2，检查当前 Phase 2：构建日志、70 项专项 final3、284 resident、机械扫描、失败弯路保留、R13 commands/assertion_trace、patch SHA 与真正 R6（original+r5-full+r5-to-r6）clean apply/字节比对、Phase 1 基线误探日志的诚实解释、禁传目录与待收口 manifest/commit/tag/push。区分实现门禁问题与审查输出后才能做的例行收口。输出可原样归档的中文报告，逐项 [BLOCKER]/[MAJOR]/[MINOR]/[INFO]，给证据路径与 GO/NO-GO；不要写文件。
```

## 审查策略

三路代理并行、关注面互斥但证据交叉：

1. 规格/代码代理攻击 TU-final、D2、R5/redecl、PCH/AST 分支；
2. 测试/对抗代理攻击假绿、断言宽度、fixture 敏感性和证据时序；
3. 交付/证据代理攻击 R13、机械扫描、真正 R6 clean apply、禁传与 Git。

并行选择用于尽早暴露不同失败类别；所有发现仍由原发现代理复审，不能由主
代理自行宣告关闭。

## BLOCKER/MAJOR 处置

- `[BLOCKER]` R7a 被 `-Werror=c99-inline-static` 升级：第一次用
  `setSeverity` 修复，但原规格代理构造候选后 pragma 反例，触发诊断状态
  逆序断言。最终改为 `DiagnosticBuilder::setWarningOnly()` 单次发射钳制，
  不再修改历史状态；三个顺序反例永久入测。规格最终复审 GO。
- `[MAJOR]` block-scope extern 误报：增加 `!hasExternalStorage()`；外部
  block extern 静默，重声明 internal mutable 仍告警。规格复审关闭。
- `[MAJOR]` C PCH chain/direct AST 旁路及 C++ PCH 非 no-op：补齐
  generate/include/chain/direct 的实际语言守卫和 CC1 round-trip；C 四路
  loud error，C++ 四路静默。规格复审关闭。
- `[MAJOR]` 机械扫描仍为 Phase 1 范围：扩展到 Phase 2 的 Basic、
  Frontend、Sema 文件和全部 13 张 resident 表；最终
  `TOTAL_FAILURES=0`。待交付代理最终复审。
- `[MAJOR]` 修复后 patch、专项与 resident 证据过时：重建最终 patch，
  独立 R6 clean apply/12 文件 byte compare；专项 159/159、resident
  284/284；规格和对抗最终复审均 GO。
- `[MAJOR]` GNU attribute、完整函数宏、pragma 函数归属、C++ chain、
  R8/R9 精确总数等测试缺口：全部加入 runner；final8 暴露宏夹具转义错误，
  final9 只修夹具后 159/159。对抗最终复审 GO。

## 当前裁定

- 规格/代码最终复审：GO，零开放 BLOCKER/MAJOR/MINOR。
- 测试/对抗最终复审：GO，零开放 BLOCKER/MAJOR/MINOR。
- 交付/证据初审的机械扫描 `[MAJOR]` 已由最终 gate 确认 RESOLVED。
- 第一次最终交付 gate：NO-GO；新 `[MAJOR]` 是 source commit 后更新
  `checkpoints.md`、`phase_2.md` 造成 manifest 两条哈希过时，且最终 gate
  原始报告尚未纳入。处置是把所有最终证据纳入后重建 manifest、全量执行
  哈希校验，再提交 evidence commit；无需重开产品实现审查。
- 修复后 gate 确认上述 manifest `[MAJOR]` RESOLVED；但 gate 按要求把自身
  报告追加到已被 manifest 收录的 raw 文件，又产生一条递归哈希失配，裁定
  NO-GO。代理给出的明确关闭条件是：本次终端追加后最后重生 manifest，
  或把终端 gate raw 作为自引用排除项。
- 主代理选择前者：本轮报告是最后一次会改变 raw 的交付 gate；把其当前
  `cc8655...` 内容、主审查文件、checkpoint/dev_memory 全部纳入最终
  manifest，执行全量 `sha256sum -c` 后直接提交 evidence commit，不再启动
  会改变已审文件的递归 gate。该处置只关闭证据自引用问题，不替代代理对
  产品、机械扫描与先前 manifest 缺陷的审查结论。

逐字归档当前哈希：

```text
626894d2d2322a82839b2ab696a3a120fa7b27d19be2f56f546769df3bd5c594  docs/review/raw/phase_2_spec_review.txt
359cc31918f09d568eb6b00431a9f4f5e518c393495afe42f3600953f0eeb0fd  docs/review/raw/phase_2_adversarial_review.txt
f5dd26cdf388b7771de6136a767300fdc91ca77f068d00767d0dba4bc6fd0c24  docs/review/raw/phase_2_delivery_review.txt
cc8655f98ca7b0a26488c11a738654e49694e7bb4b0722d000d851ab6fcf489e  docs/review/raw/phase_2_delivery_final_review.txt
```

## 逐字原始附录

以下内容由 raw 文件机械拼接，字节内容不作改写。


===== RAW FILE: docs/review/raw/phase_2_spec_review.txt =====

===== Phase 2 首次审查 prompt 原文 =====
你现在担任 Phase 2 独立规格/代码审查 subagent。只读，不修改任何文件。工作区 /home/toolchain/development/AI_Comparision/Codex_Workspace。请完整对照 docs/llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final-r7.md §3.2(R6/R7a/R7b)、§3.7 PCH、§8 与 docs/llvm_optimize_docs/m1-workorder-v2.md PR-2，审查 llvm/ 当前 Phase 2 diff，重点攻击：TU-final R5 复核/T3b、GNUInlineAttr redecls、local static/thread mutable、internal-linkage mutable/immutable、string literal/internal function、R8/R9 退出仍告警、C++/GNU89 静默、诊断位置与 -Werror/-Wno-error、PCH 生成和消费守卫。特别判断 R7a 在 -Werror=c99-inline-static 下升级是否与 D2 冲突。输出可原样归档的中文报告，逐项 [BLOCKER]/[MAJOR]/[MINOR]/[INFO]，给文件:行号、反例/复现命令和修复建议；零发现也须列攻击面覆盖声明与 GO/NO-GO。不要写文件。

===== Phase 2 首次原始报告 =====
Phase 2 独立规格/代码审查报告

审查结论：发现 1 项 [BLOCKER]、3 项 [MAJOR]。当前结论为 NO-GO；在 D2 严重度冲突完成设计仲裁、其余 MAJOR 修复并补测前，Phase 2 不应放行。

[BLOCKER] R7a 在 `-Werror=c99-inline-static` 下被升级为 error，直接违反 D2

- 位置：
  - `llvm/clang/include/clang/Basic/DiagnosticSemaKinds.td:6287-6294`
  - `llvm/clang/include/clang/Basic/DiagnosticGroups.td:808`
  - `llvm/clang/lib/Sema/Sema.cpp:1250-1264`
- 问题：mutable（R6/R7b）与 immutable（R7a）两个诊断属于同一个 `C99InlineStatic` 组。Clang 的 `-Werror=<group>` 会把组内全部诊断映射为 error，因此当前无法实现 D2 的“R6+R7b 阶段 2 error / R7a warning”。
- 实测反例：
  ```sh
  llvm-build/bin/clang -std=c11 -Wno-static-local-in-inline \
    -Werror=c99-inline-static -fsyntax-only \
    docs/test_logs/phase_2_diagnostics_final3/work/const-internal.c
  ```
  当前返回 1：
  ```text
  error: C99 inline function 'f' references immutable internal state...
  [-Werror,-Wc99-inline-static]
  ```
- 影响：阶段 2 的规定注入方式会把只含 `static const`、字符串字面量或 internal function 的 R7a 包错误阻断；这不是普通误报，而是发布策略与冻结决策 D2 直接冲突。
- 规格冲突判断：是，当前单一 warning group 的自然 Clang 语义与 D2 选择性升级不兼容。仅给 immutable 诊断增加 `DefaultWarnNoWerror` 也不足以修复：它可以抵抗全局 `-Werror`，但显式 `-Werror=c99-inline-static` 会直接把整个组映射成 Error。
- 修复建议：先做设计仲裁并记录 conflict。若保持 D2，必须将 R7a 与 R6/R7b 的 error 控制拆开，并同时定义：
  1. `-Wc99-inline-static` 如何启用两类诊断；
  2. `-Werror=c99-inline-static` 如何只升级 mutable 类；
  3. pragma、直接 `-cc1` 与 `-Wno-error=c99-inline-static` 如何保持同义。
  不能仅修改测试期望为 R7a error。
- 必补测试：分别对 mutable、static const、string literal、internal function 执行 `-Werror=c99-inline-static` 和其后的 `-Wno-error=c99-inline-static`，明确断言返回码及 warning/error 拼写。现有 70/70 仅测试了 mutable，未覆盖本冲突。

[MAJOR] block-scope `extern` 被误判成 local mutable static/thread state

- 位置：`llvm/clang/lib/Sema/Sema.cpp:1203-1207`
- 原因：`VisitVarDecl` 只检查 `StorageDuration` 与顶层 const；函数体中的 block-scope `extern` VarDecl 也具有 `SD_Static` 或 `SD_Thread`，因此会被当作本地可复制状态。相同 external object 直接从文件作用域引用时却不告警，结果取决于是否在函数体内重复写了一条 `extern` 声明。
- 反例：
  ```sh
  printf '%s\n' \
    'extern int state;' \
    'inline int f(void){ extern int state; return state; }' \
    'int g(void){ return f(); }' |
    llvm-build/bin/clang -x c -std=c11 \
      -Wno-static-local-in-inline -Wc99-inline-static -fsyntax-only -
  ```
  当前错误地产生 mutable warning。`extern _Thread_local int state` 同样误报。
- 影响：external linkage 对象跨 TU 绑定到同一外部定义，不属于 fallback copies 的分裂状态风险；在阶段 2 `-Werror=` 下会造成无理由构建失败。现有 `external-state.c` 只覆盖文件作用域 `extern`，没有覆盖 block-scope redeclaration。
- 修复建议：`VisitVarDecl` 的 local-static 路径至少限定为函数内声明且没有 external storage，例如：
  ```cpp
  VD->isLocalVarDecl() && !VD->hasExternalStorage() &&
  (VD->getStorageDuration() == SD_Static ||
   VD->getStorageDuration() == SD_Thread)
  ```
  若 block-scope extern 最终具有 internal linkage，仍应由 `VisitDeclRefExpr` 的 formal-linkage 路径按 R7b 捕获。
- 必补测试：block-scope external `extern int`、`extern _Thread_local int` 零诊断；block-scope extern 重声明既有 file-static 对象仍发 mutable 诊断。

[MAJOR] PCH 守卫只覆盖 `GeneratePCH` 与 `ImplicitPCHInclude`，存在两条实际消费旁路

- 位置：
  - 当前守卫：`llvm/clang/lib/Frontend/FrontendAction.cpp:930-935`
  - precompiled AST 提前返回路径：`FrontendAction.cpp:831-877`
  - chained PCH 路径：`FrontendAction.cpp:1121-1128`
  - chained PCH 实际生成/读取：`llvm/clang/lib/Frontend/ChainedIncludesSource.cpp:90-194`
- 问题一：precompiled AST/PCH 作为主输入时，在 `831-877` 已加载并返回，永远到不了 `930-935` 的守卫。
- 实测：
  ```sh
  llvm-build/bin/clang -cc1 -x ast \
    docs/test_logs/phase_2_diagnostics_final3/work/base.pch \
    -fc99-inline-fallback -fsyntax-only
  ```
  当前返回 0，未发规定的 loud error。
- 问题二：`-chain-include` 明确“turning it into PCH”，但 `ChainedIncludes` 非空时 `ImplicitPCHInclude` 仍为空，当前守卫不命中。
- 实测：
  ```sh
  llvm-build/bin/clang -cc1 -std=c11 -fc99-inline-fallback \
    -chain-include docs/test_logs/phase_2_diagnostics_final3/work/pch.h \
    -fsyntax-only \
    docs/test_logs/phase_2_diagnostics_final3/work/pch-use.c
  ```
  当前返回 0，并真实执行内存 PCH 生成与消费。
- 影响：违反 PR-2“flag×PCH 响亮报错，非静默丢候选位”的硬要求；后一条路径还会把候选声明置于 ExternalSemaSource，正是守卫要避免的静默候选丢失风险。
- 修复建议：把检查提前到所有 precompiled-input 分支之前，并统一覆盖：
  - `ProgramAction == GeneratePCH`
  - `Input.getKind().getFormat() == InputKind::Precompiled`
  - `ImplicitPCHInclude` 非空
  - `ChainedIncludes` 非空
  同时保留正常无 flag PCH 路径。
- 必补测试：现有 generate/`-include-pch` 两格之外，增加 direct precompiled input 和 `-chain-include` 两格，均要求非零返回且只有正式 PCH guard error。

[MAJOR] C++ PCH 被 `-fc99-inline-fallback` 拒绝，违反 C++ 三选项静默 no-op

- 位置：`llvm/clang/lib/Frontend/FrontendAction.cpp:930-935`
- 原因：PCH 守卫没有排除 `LangOpts.CPlusPlus`。PR-1 与规格 §3.1 明确 C++ 模式三选项均为静默 no-op；C++ 下既不产生候选状态，也不存在该 C-only lang flag 的候选序列化风险。
- 实测：
  ```sh
  llvm-build/bin/clang -std=c++17 -x c++-header \
    -fc99-inline-fallback \
    docs/test_logs/phase_2_diagnostics_final3/work/pch.h \
    -o /dev/null
  ```
  当前返回 1：
  ```text
  error: -fc99-inline-fallback is not supported when generating or consuming a precompiled header
  ```
- 影响：普通 C++ 编译虽静默，但 C++ PCH 构建/消费出现新硬错误，三选项并非完整 no-op。
- 修复建议：PCH guard 同时限定 `!CI.getLangOpts().CPlusPlus`。C 模式 GNU89 的 flag×PCH 仍按 §3.7 响亮失败；普通 GNU89 `-Wc99-inline-static` 已正确静默。
- 必补测试：C++ PCH 生成和消费各一格，带 `-fc99-inline-fallback -Wc99-inline-fallback -Wc99-inline-static -Werror`，要求成功且 stderr 为空。

[INFO] 已核对且符合规格的攻击面

- TU-final/T3b：诊断在 `Sema::ActOnEndOfTranslationUnit()` 调用，候选判定使用最终 redecl/GVA；early/late external redeclaration 均零诊断。
- R1：`GNUInlineAttr` 遍历全部 redecls；GNU attr 用例零诊断。
- R6：正常 function-local static 与 `_Thread_local` mutable 均命中；function-local static const 按现有目标不命中。
- R7b：file-static mutable object 命中 mutable 诊断。
- R7a：file-static const、string literal、internal function 均命中 immutable/transitive-risk 诊断；`__func__`/`__FILE__` 的 StringLiteral 子节点也能命中。
- R8/R9：candidate 判定不排除 weak/used/address-taken，现有 weak、R9 address、R8+R9 用例均在退出 fallback 后继续产生 static-state warning。
- C++/GNU89 普通编译：`-Wc99-inline-static` 静默，未见 unknown-warning-option。
- 诊断位置：使用 `Def->getLocation()`，命令行与 pragma 的启用、忽略、升级路径均按定义位置处理。
- Mutable 的 `-Werror=` 与 `-Wno-error=`：现有测试行为正确；问题仅在 D2 要求的 R7a 选择性 warning 未实现。
- 基础证据：Phase 2 定向测试显示 70/70，常驻矩阵地址 44/44、VLA 48/48、warning 76/76、Release 12/12 均绿；但上述四个攻击面不在现有断言中，因此全绿不能核销这些发现。
- `git diff --check` 通过，`ninja -C llvm-build -n clang` 为 `no work to do`，实测编译器与当前源码同步。

最终裁决：NO-GO。至少必须先处理 D2 [BLOCKER]，并修复 block-scope extern、PCH 旁路和 C++ PCH 三项 [MAJOR]。

===== Phase 2 修复后复审 prompt 原文 =====
Phase 2 修复后规格/代码复审（原文将归档）。只读，不修改文件。工作区同前。请基于当前最新源码与证据逐项验收你原审发现的 1 BLOCKER + 3 MAJOR：D2 下 mutable 在 -Werror=c99-inline-static 为 error 而 R7a 在显式/global/pragma error 下仍 warning；block-scope extern 与 file-static redecl；C PCH generate/include/chain/direct AST 全部 loud error；C++ 普通/PCH/direct AST 三选项真正静默 no-op（含生成消费两侧选项交叉）；并检查最终 tests/diagnostics runner 的 140/140、284 resident、最终 patch b83c20ce... 的 R6 clean apply/逐文件比对、diff check。尤其审查 CompilerInvocation 的 precompiled CC1 round-trip 处理与 LangOptions Benign 是否引入新语义问题。输出可原样归档的中文复审报告，逐项给 RESOLVED/OPEN 与 [BLOCKER]/[MAJOR]/[MINOR]/[INFO]，最后明确 GO/NO-GO；不要写文件。

===== Phase 2 修复后原始报告 =====
Phase 2 修复后规格/代码复审报告

复审结论：原 3 项 [MAJOR] 已解决；D2 的表面行为虽然满足现有测试，但其实现引入可稳定触发的断言崩溃，因此原 [BLOCKER] 仍为 OPEN。最终裁决：NO-GO。

[OPEN][BLOCKER] D2 的 R7a 强制降级实现会破坏诊断状态顺序并使 Clang 崩溃

- 位置：`llvm/clang/lib/Sema/Sema.cpp:1264-1275`
- 当前实现：发现 immutable 诊断被映射为 Error 时，在 TU-final 阶段调用：
  ```cpp
  DiagnosticsEngine::setSeverity(..., Warning, Loc);
  ```
- 已确认的正向行为：
  - 显式 `-Werror=c99-inline-static`：R7a 为 warning。
  - 全局 `-Werror`：R7a 为 warning。
  - `#pragma clang diagnostic error "-Wc99-inline-static"`：R7a 仍为 warning。
  - mutable 在上述 error 模式下仍为 error。
  现有 final7 证据均符合 D2。
- 但该实现不安全：`setSeverity` 会向 `DiagStateMap` 添加一个位于 `Loc` 的状态转换。这里是在 `ActOnEndOfTranslationUnit()` 中对历史定义位置追加映射；若该候选后面出现过任何诊断 pragma，当前最后状态点的 offset 大于候选位置，违反 `DiagStateMap::append()` 的严格递增约束。
- 稳定复现：
  ```sh
  printf '%s\n' \
    'static const int s=1; inline int f(void){return s;}' \
    '#pragma clang diagnostic ignored "-Wunused-variable"' \
    'int g(void){return f();}' |
    llvm-build/bin/clang -x c -std=c11 \
      -Werror=c99-inline-static -fsyntax-only -
  ```
  当前 assertions 构建触发：
  ```text
  Diagnostic.cpp:182: Assertion `Last.Offset <= Offset &&
  "state transitions added out of order"' failed.
  ```
- Release 构建也不安全：断言消失后，`StateTransitions` 变为非排序序列，而查询使用 `partition_point`，后续位置映射结果不再可靠。
- 根因：原审指出的单组选择性升级冲突没有从诊断模型上解决，只是在报告前回写历史 diagnostic state。
- 修复要求：
  - 删除 TU-final 对历史 `SourceLocation` 调用 `setSeverity` 的方案。
  - 通过不会修改历史状态序列的诊断分组/参数映射或正式 per-diagnostic no-error 机制实现 D2。
  - 若现有 Clang 诊断模型无法同时满足单一公开组、显式 `-Werror=<group>` 与 R7a 永不升级，应重新做设计仲裁，不应继续用 Sema 层状态改写规避。
- 必补回归：
  - immutable 候选之后存在无关 pragma；
  - header 中候选、主文件后续 push/pop；
  - 多个 immutable 候选之间存在 pragma；
  - assertions 与 Release 构建均要求不崩溃、R7a 为 warning。
- 因此原 D2 [BLOCKER] 状态仍为 OPEN。

[RESOLVED][MAJOR] block-scope external 对象误报

- 修复位置：`llvm/clang/lib/Sema/Sema.cpp:1203-1208`
- 核销：local-static 路径现在要求 `isLocalVarDecl()` 且 `!hasExternalStorage()`。
- 证据：
  - block-scope `extern int`：零诊断。
  - block-scope `extern _Thread_local int`：零诊断。
  - block-scope extern 重声明既有 file-static 对象：仍通过 DeclRef formal-linkage 路径产生 mutable warning。
- final7 对应断言全部 PASS。
- 状态：RESOLVED。

[RESOLVED][MAJOR] C PCH 守卫旁路

- 修复位置：
  - 常规 generate/include/chain：`llvm/clang/lib/Frontend/FrontendAction.cpp:763-770`
  - preprocessor replay AST：`FrontendAction.cpp:785-793`
  - direct precompiled AST：`FrontendAction.cpp:856-866`
- 覆盖结果：
  - C PCH generate：loud error。
  - C `-include-pch` consumption：loud error。
  - C `-chain-include`：loud error。
  - C direct `-x ast`：加载语言模式后 loud error。
  - 显式 `-fno-c99-inline-fallback` consumption：允许。
- final7 上述测试均 PASS。
- 状态：RESOLVED。

[RESOLVED][MAJOR] C++ 普通/PCH 模式未完整静默 no-op

- 修复位置：`llvm/clang/lib/Frontend/FrontendAction.cpp:764,790,863` 均以实际 C++ 语言模式排除守卫。
- 证据覆盖：
  - 普通 C++ 三选项 + `-Werror`：静默成功。
  - 带三选项生成 C++ PCH：静默成功。
  - 带三选项消费带选项 C++ PCH：静默成功。
  - direct C++ AST + 三选项：静默成功。
  - 带选项 PCH 由无选项消费者使用：成功。
  - plain PCH 由带选项消费者使用：成功。
- 未见 unknown-warning、argument-unused 或 PCH mismatch。
- 状态：RESOLVED。

[RESOLVED][INFO] precompiled CC1 round-trip 与 LangOptions Benign

- 位置：
  - `llvm/clang/lib/Frontend/CompilerInvocation.cpp:3747-3758`
  - `CompilerInvocation.cpp:4058-4073`
  - `llvm/clang/include/clang/Basic/LangOptions.def:189`
- 核销：
  - precompiled/LLVM IR/CIR 输入现在显式解析并重新生成 `-fc99-inline-fallback`，满足 assertions 构建的 CC1 参数 round-trip。
  - `FrontendAction` 在 AST 加载前保存 request bit；direct AST 加载后使用序列化 AST 的真实 C/C++ 模式决定拒绝或允许，避免把初始未知语言误当 C。
  - `Benign` 与该选项的性质一致：它不改变 AST 构造，只影响 C CodeGen；C PCH 路径已被守卫，C++ 路径本身无语义，模块 hash 不因该 codegen-only bit 分裂是合理行为。
  - 未发现 Benign 引入新的 C/C++ PCH mismatch 或候选语义泄漏。
- 状态：RESOLVED。

[RESOLVED][INFO] 测试、patch 与机械证据

- Phase 2 diagnostics final7：140/140，0 FAIL。
- resident final：284/284，0 FAIL。
- 最终 patch：
  ```text
  b83c20ce8286563a7204702c609052b64780339d6977b7adc97f4da238ff08c4
  ```
- 独立 R6 worktree：
  - R5 full + R5→R6 建基成功；
  - Phase 2 patch clean apply PASS；
  - patch diff check PASS；
  - 10 个最终相关文件逐字节比对全部 PASS；
  - `PHASE2_STATE_BYTE_COMPARE=PASS`。
- 当前 `git diff --check` 通过；`ninja -C llvm-build -n clang` 为 `no work to do`。
- 这些证据证明 patch 可复现且现有矩阵全绿，但 final7 未包含“immutable 候选之后再出现 pragma”的状态顺序攻击面，不能核销上述 OPEN BLOCKER。

最终裁决：NO-GO。原 3 项 MAJOR 已关闭，但 D2 当前实现会在合法源代码上使编译器崩溃，必须修复并补测后才能放行 Phase 2。

===== Phase 2 最终规格复审 prompt 原文 =====
Phase 2 最终规格复审（请只修改你已创建的 docs/review/raw/phase_2_spec_review.txt 归档文件，不改其他文件）：复核当前 llvm diff，重点检查新机制 DiagnosticBuilder::setWarningOnly() + Diagnostic.cpp 单次发射钳制，以及 Sema.cpp 的直接 DiagnosticsEngine::Report(...).setWarningOnly()。确认它不再调用 setSeverity 写入历史 SourceLocation 状态，不会触发 pragma 状态顺序 assertion；确认 mutable 仍可被 global/显式/pragma -Werror 升级，R7a 对三类 error mapping 始终 warning，ignored 仍不发射。核验 docs/test_logs/phase_2_build_after_review5.log、phase_2_diagnostics_final9（159/159）、phase_2_resident_final2（284/284）、phase_2_mechanical_scan_final2.log、phase_2_patch_clean_apply_final2.log（R6 clean apply+12文件 byte compare）与当前 patch SHA。也复核 block extern、GNU attr、C/C++ PCH chain/direct AST。输出可原样归档的中文报告：逐项 [BLOCKER]/[MAJOR]/[MINOR]/[INFO]，最终 GO/NO-GO。请把本条 prompt 原文和你本轮原始报告原样追加到 phase_2_spec_review.txt，并回复该文件新 SHA-256。

===== Phase 2 最终规格复审原始报告 =====
Phase 2 最终规格复审报告

复审结论：未发现 [BLOCKER]、[MAJOR] 或 [MINOR]。此前 D2 状态顺序崩溃已按诊断模型修复，指定构建、159 格诊断、284 格常驻矩阵、机械扫描和 R6 clean-apply 证据全部通过。最终裁决：GO。

[BLOCKER] 无。

[MAJOR] 无。

[MINOR] 无。

[INFO] D2 warning-only 单次发射机制符合冻结语义

- 实现位置：
  - `llvm/clang/include/clang/Basic/Diagnostic.h:1257-1259,1268-1273,1335-1343`
  - `llvm/clang/lib/Basic/Diagnostic.cpp:681-685,753-769,786-798`
  - `llvm/clang/lib/Sema/Sema.cpp:1250-1273`
- `DiagnosticBuilder::setWarningOnly()` 只在当前 builder 上设置 `IsWarningOnly`；`Clear()` 会复位该位，stealing copy constructor 会把该位随本次诊断转移，不会泄漏给后续诊断。
- 正常发射路径在 `getDiagnosticLevel(DiagID, Loc)` 完整求出定义位置的 mapping 后，仅当结果为 Error/Fatal 时把本次 `DiagLevel` 钳制为 Warning。Ignored 不满足 `>= Error`，随后仍在 `ProcessDiag()` 的 ignored 分支被抑制；强制发射分支也采用相同钳制规则。
- 钳制发生在错误计数、`DiagnosticErrorTrap`、`ErrorOccurred`、error limit 等状态更新之前，因此 R7a 不会留下“输出是 warning、内部却记为 error”的不一致状态。
- `Sema.cpp` 对 mutable 仍走普通 `S.Diag(...)`，只有 immutable R7a 使用：
  ```cpp
  S.getDiagnostics()
      .Report(Loc, diag::warn_c99_inline_static_immutable)
      .setWarningOnly()
      << Def;
  ```
  该直接 `Report` 最终仍进入标准 `EmitDiagnostic`/`ProcessDiag`，没有绕过 warning group、ignored mapping、计数或诊断消费者。
- 当前新增 diff 中没有 `setSeverity(...)` 调用；旧方案在 TU-final 向历史 `SourceLocation` 追加 `DiagStateMap` 状态点的路径已完全删除。
- assertions 构建已独立复现：
  - mutable 在显式 `-Werror=c99-inline-static`、全局 `-Werror`、pragma error 三种映射下均返回 1，并显示 `[-Werror,-Wc99-inline-static]`；
  - R7a 在上述三种映射下均返回 0，并保持 `[-Wc99-inline-static]` warning；
  - pragma ignored 与命令行 `-Wno-c99-inline-static` 均零发射；
  - immutable 候选之后有无关 pragma、header 候选之后有 push/pop、两个候选之间有 pragma 的用例均返回 0，不再触发 `state transitions added out of order` assertion。
- `llvm-build/CMakeCache.txt` 确认 `LLVM_ENABLE_ASSERTIONS=ON`。D2 状态：RESOLVED。

[INFO] block-scope extern 与 GNUInlineAttr redecls 复核通过

- `llvm/clang/lib/Sema/Sema.cpp:1203-1225`：
  - block-scope `extern int` 和 `extern _Thread_local int` 均零 `-Wc99-inline-static` 诊断；
  - block-scope extern 重声明 file-static mutable 对象仍经 formal-linkage 路径发一条 mutable warning。
- `llvm/clang/lib/Sema/Sema.cpp:1173-1186` 遍历全部 function redecls 检查 `GNUInlineAttr`。合法的早期声明和定义位置 attribute 用例均静默退出；定义之后才出现的 attribute 被 Clang 原生拒绝并忽略，因此仍发 static-state warning，符合实际生效态。
- GNU89 普通路径仍静默，未见本轮修改引入候选或诊断泄漏。

[INFO] C/C++ PCH generate、include、chain 与 direct AST 守卫复核通过

- 守卫位置：
  - `llvm/clang/lib/Frontend/FrontendAction.cpp:763-770`
  - `FrontendAction.cpp:785-793`
  - `FrontendAction.cpp:846-866`
  - precompiled CC1 round-trip：`llvm/clang/lib/Frontend/CompilerInvocation.cpp:3747-3758,4058-4073`
- 独立复现中，C PCH generate、`-include-pch`、`-chain-include`、direct `-x ast` 四条路径均返回 1，且发正式 loud error。
- C++ 普通编译、PCH generate、include、chain、direct AST 在三选项与 `-Werror` 同开时均返回 0、无 c99-inline/unknown-option/mismatch 诊断，继续满足静默 no-op。
- `LangOptions::C99InlineFallback` 的 Benign 分类与 CC1 round-trip 未引入新的 PCH 语义分裂；C 路径由守卫拒绝，C++ 路径无语义。

[INFO] 构建、测试与机械证据核验通过

- `docs/test_logs/phase_2_build_after_review5.log`：`clang`/`lld` 共 787 个构建步骤完成，`BUILD_AFTER_REVIEW5_EXIT=0`；当前 `ninja -C llvm-build -n clang` 为 `no work to do`。
- `docs/test_logs/phase_2_diagnostics_final9`：`results.csv` 含 159 条结果，159 PASS、0 FAIL；`summary.txt` 为 159/159。
- `docs/test_logs/phase_2_resident_final2`：13 个 CSV 的数据行合计 284，0 fail；console 汇总为 resident matrix passed。
- `docs/test_logs/phase_2_mechanical_scan_final2.log`：`TOTAL_FAILURES=0`，包含 `r7a-warning-only-without-state-mutation`、C PCH 四类守卫以及矩阵行数/唯一 ID/零失败检查。
- `docs/test_logs/phase_2_llvm_diff_check_final2.log`：`LLVM_DIFF_CHECK_FINAL2_EXIT=0`；当前 `git diff --check` 也通过。
- `docs/test_logs/phase_2_patch_clean_apply_final2.log`：
  - R5 full 与 R5→R6 建基通过；
  - `PHASE2_R6_CLEAN_APPLY_CHECK=PASS`；
  - `PHASE2_PATCH_DIFF_CHECK=PASS`；
  - 12 个最终相关文件逐字节比对均 PASS；
  - `PHASE2_STATE_BYTE_COMPARE=PASS`、`CLEAN_APPLY_EXIT=0`、`CLEANUP=PASS`。
- 当前 `patches/Codex-clang-phase2.patch` SHA-256 与 clean-apply 日志一致：
  ```text
  a46325436fa499999e4ca9f2bbd400eab27f00f539c3a99e3d33b81163f0af62
  ```
- 当前源码上对该 patch 执行 reverse apply check 通过，进一步确认归档 patch 与工作树 Phase 2 状态一致。

最终裁决：GO。原 D2 [BLOCKER] 已关闭，原 3 项 [MAJOR] 保持关闭；Phase 2 可进入后续 gate。

===== RAW FILE: docs/review/raw/phase_2_adversarial_review.txt =====

===== Phase 2 首次对抗审查 prompt =====

你现在担任 Phase 2 独立测试有效性/对抗审查 subagent。只读，不修改文件。工作区 /home/toolchain/development/AI_Comparision/Codex_Workspace。审查 tests/diagnostics/run_phase2_diagnostics.sh、docs/test_logs/phase_2_diagnostics_final1/final2/final3、docs/test_logs/phase_2_resident、phase_2_build.log、phase_2_patch_clean_apply.log 与 llvm/ 当前 diff。攻击测试假绿和遗漏：数组/typedef const、local static const、thread_local、同函数两类状态、多个函数计数、宏/header 位置、pragma mapping、全局 -Werror 与 -Werror= 升降、R8+R9、unreferenced、late extern、PCH 生成/消费及输出残留、C++ 三选项、GNU attr/redecl 顺序、诊断副作用和 284 resident 真实性。输出可原样归档的中文报告，逐项 [BLOCKER]/[MAJOR]/[MINOR]/[INFO]，给路径行号、反例/命令、修复建议；零发现也要覆盖声明和 GO/NO-GO。不要写文件。

===== Phase 2 首次原始报告 =====

# Phase 2 独立测试有效性／对抗审查报告

审查方式：只读审查；未修改工作区文件。审查期间主工作树持续吸收 review 修复，以下结论基于 03:10 左右的最新快照。

## 总结裁定

- 当前实现反例复测：**GO**
- 当前 Phase 2 交付与证据闭环：**NO-GO**
- 原因：1 项 `[BLOCKER]`、1 项 `[MAJOR]`、1 项 `[MINOR]`。

## 发现

### [BLOCKER] 交付 patch、clean-apply 与正式测试日志均未同步最新实现

当前 LLVM diff 已是 10 文件、468 行新增，并包含 review 修复：

- `llvm/clang/lib/Sema/Sema.cpp:1203-1208`：排除 block-scope external storage。
- `llvm/clang/lib/Sema/Sema.cpp:1264-1275`：保证 R7a 在 `-Werror` 下仍为 warning。
- `llvm/clang/include/clang/Basic/LangOptions.def:189`：`C99InlineFallback` 改为 `Benign`，保证 C++ PCH 真正 no-op。
- `llvm/clang/lib/Frontend/CompilerInvocation.cpp:3751-3756,4064-4073`：保留 direct AST 输入的显式 flag。
- `llvm/clang/lib/Frontend/FrontendAction.cpp:763-769,790-793,846-865`：覆盖生成、隐式消费、chain 和 direct AST PCH 路径。

但现有交付 patch 仍是旧状态：

- `patches/Codex-clang-phase2.patch:248-253` 的 PCH guard 没有 C++、chain、direct-AST 修复。
- `patches/Codex-clang-phase2.patch:304-308` 会把 block-scope `extern` 误判为 mutable state。
- `patches/Codex-clang-phase2.patch:360-365` 没有 R7a 严重度修复。
- patch 不含 `CompilerInvocation.cpp` 和 `LangOptions.def` 的最新变化。
- 当前 patch SHA 仍为  
  `860fc1931b02af047116db942842f824a793471599431c7e9f5db37814021864`。

`docs/test_logs/phase_2_patch_clean_apply.log:33,40-60,62-66` 的 clean-apply 与逐文件 `cmp` 因而只证明旧 patch 能复现旧工作树，不能证明当前状态。

正式测试证据也存在时间错位：

- `phase_2_diagnostics_final5/summary.txt:1-3` 为 120/120，但当前 runner 随后又增加了 direct-AST `-fno-` 与 C++ direct-AST 断言，尚无对应正式归档结果。
- `phase_2_resident/summary.txt:1-13` 早于全部 review 修复。
- `phase_2_build.log` 和旧 clean-apply 同样早于当前源码。
- 只有增量构建日志证明最新修复成功链接，尚未形成统一的最终证据链。

影响：实际下发 `Codex-clang-phase2.patch` 会重新引入已经发现并修复的 D2、block extern、PCH/C++ 问题。

修复要求：

1. 从真正 R6 基线重新生成累积 Phase 2 patch，纳入当前全部 10 个 LLVM 文件。
2. 在真正 R6 clean worktree 上 apply、`diff --check`，并对 10 文件逐字节 `cmp`。
3. 用最终 patch SHA 重建。
4. 重跑最新版专项 runner 和 284 resident，归档编译器、源码、runner 与 patch SHA。

### [MAJOR] 最新专项 runner 仍遗漏数个用户明确要求的攻击轴

runner 已从 70 项扩充，补上了 block extern、D2、全局 `-Werror`、direct/chain PCH、C++ PCH 双向兼容等关键回归，但仍有以下永久断言缺口：

1. **数组／typedef const 只有 local negative，没有 file-static positive。**

   `tests/diagnostics/run_phase2_diagnostics.sh:213-220,366-369` 只证明 function-local `static const` 数组和 typedef const 不告警；没有证明 file-static internal 数组及 typedef const 被归为 R7a。

2. **没有真实 header＋宏展开位置断言。**

   规格要求诊断位于 header 展开点；runner 没有包含宏定义文件、header 展开文件以及精确 `header:line:column` 检查。

3. **pragma mapping 仅覆盖单一全局 pragma。**

   `tests/diagnostics/run_phase2_diagnostics.sh:244-258,424-437` 没有覆盖 push/ignore/function/pop/function 或定义后改变 pragma 的 TU-final 位置映射。

4. **GNU inline attribute 没有 redecl 顺序矩阵。**

   `tests/diagnostics/run_phase2_diagnostics.sh:187-192,339-341` 只有 attribute 与定义同处的一种形态，未固化 attribute-before-definition、attribute-after-definition、definition-attribute-before-plain-redecl。

5. **R8+R9 只断言 static warning，没有同命令联合验证 exclusion。**

   `tests/diagnostics/run_phase2_diagnostics.sh:168-173,319-321` 未同时开启 `-Wc99-inline-fallback`，因此不能证明 static warning 与 `(excluded: used,address-taken)` 同时存在且原因顺序固定。

6. **没有 `-Wc99-inline-static` 纯诊断对象字节一致性。**

   runner 中没有 `cmp`/SHA 断言。规格 §5 要求纯 `-W` 不改变产物。

建议把以下反例固化进 runner：

```sh
# file-static const array / typedef const => exactly one R7a warning
# header macro expansion => diagnostic points to expansion line in header
# pragma push/ignore/pop => only enabled definition warns
# GNU attr before/after definition => zero static warning
# -f + both warnings on R8+R9 => static + ordered exclusion
# baseline.o vs -Wc99-inline-static warn.o => cmp -s
```

这些形态在本次独立手工探针中均通过，但没有永久回归保护，仍可能出现“专项全绿、关键轴失守”。

### [MINOR] 原始构建日志缺少自包含的实际命令与输入哈希

`docs/test_logs/phase_2_build.log:1` 直接从 `[1/850]` 开始，`phase_2_build.log:2502` 只有 `BUILD_EXIT=0`。实际命令仅在 `docs/dev_memory/phase_2.md:61-63` 以叙述形式保存。

建议最终构建日志开头写入：

- 完整 `cmake --build ...` 命令；
- LLVM HEAD；
- patch SHA；
- 10 个改动文件 SHA；
- clang 输出 SHA；
- runner SHA。

## [INFO] 历史专项日志真实且弯路保留完整

- final1：56/70，14 项失败。
- final2：69/70，仅 ELF 符号匹配过宽失败。
- final3：70/70。
- final4：115/117，真实暴露 direct-AST PCH 两项失败。
- final5：120/120，direct-AST 修复后通过。

失败没有被删除或改写，迭代轨迹可信。PCH 用例也同时断言返回码、正式错误文本和输出文件不存在，不属于只看 stderr 的假绿。

## [INFO] 284 resident 结果真实，不是人工汇总

`docs/test_logs/phase_2_resident/summary.txt:1-13` 的行数为：

`44+48+76+12+4+25+4+6+6+32+16+6+5=284`

全部 `failed=0`。配套证据包括：

- `commands.log` 700 行；
- `assertion_trace.log` 28,021 行；
- 13 张逐行 CSV；
- C++ 三选项真实命令见 `commands.log:534`；
- 原因顺序见 `extra_contracts.csv:20-22` 与 `reason_matrix.csv:2-7`。

我还以最新 03:09 编译器独立输出到 `/tmp` 重跑全部 resident：284/284、rc=0。因此历史 resident 不是伪造，最新实现也未引入回归；问题只是正式归档仍是旧快照。

## [INFO] 最新实现的指定攻击面独立复测结果

以下均已用最新编译器验证：

- local static const、const array、typedef const：零 mutable warning。
- file-static const array／typedef const：一个 R7a warning。
- `_Thread_local` mutable：一个 mutable warning；const TLS 零诊断。
- 同函数 mutable＋immutable：各一条；多个函数计数准确。
- block-scope `extern int`、`extern _Thread_local`：零诊断；重声明 file-static 对象仍告警。
- `-Werror=c99-inline-static` 与全局 `-Werror`：mutable 为 error，R7a 保持 warning；`-Wno-error=` 有效。
- header 宏展开：诊断位于 header 展开行，并附宏定义 note。
- pragma push/pop：定义位置映射正确。
- R8+R9：同时产生 static warning 和 `(excluded: used,address-taken)`。
- unreferenced、late extern：符合预期。
- C PCH 生成、普通消费、chain、direct AST：flag 下均 loud error；输出无残留。
- C++ 普通源、PCH 生成／消费双向交叉、direct AST：三选项在 `-Werror` 下静默成功。
- GNU attribute 三种 redecl 顺序：均无 static warning。
- 纯 `-Wc99-inline-static` 对象与基线逐字节相同，SHA 均为  
  `9e2dfeba40e75f2d0aad91b5abd81bca41e37feff7c5640e2c478376185a4a0a`。

## 最终结论

**当前实现本身未发现残留语义缺陷，但交付状态为 NO-GO。**

必须先重新生成最终 patch、完成真正 R6 clean-apply、以最终 runner 重跑专项与 284 resident，并补齐上述永久攻击断言。完成后可转 GO。

===== Phase 2 修复后复审 prompt =====

Phase 2 修复后测试有效性/对抗复审（本 prompt 原文将归档）。只读，不修改文件。请以当前最新状态复核：tests/diagnostics/run_phase2_diagnostics.sh 与 final7=140/140 是否已永久覆盖你最终报告的 file-static const array/typedef const、真实 header+macro 定位、pragma push/pop、GNU inline redecl 顺序、R8+R9 联合 static+有序 exclusion、纯 -W object byte identity；复核 C/C++ PCH direct/chain/双向交叉。检查最终 resident_final=284/284、patch SHA b83c20ce...、phase_2_patch_clean_apply_final.log 的真正 R6 apply 与 10 文件 byte compare、final build provenance。对 runner 断言是否假绿继续攻击。输出可原样归档中文报告，逐项 RESOLVED/OPEN 和严重度，最后 GO/NO-GO；不要写文件。

===== Phase 2 修复后原始报告 =====

# Phase 2 修复后测试有效性／对抗复审报告

审查方式：只读；未修改工作区文件。基于当前 `final7=140/140`、`resident_final=284/284` 和 patch SHA `b83c20ce...`。

## 总结裁定

- 当前编译器实现：未发现新的实质行为缺陷。
- Patch／clean-apply／构建／resident 证据：已闭合。
- 专项 runner 有 2 项 `[OPEN][MAJOR]` 假绿、3 项 `[OPEN][MINOR]` 覆盖或精确性缺口。
- 最终裁定：**NO-GO**。阻断原因仅为专项测试有效性，不是实现或交付 patch 缺陷。

## 逐项复审

### [RESOLVED][INFO] file-static const array／typedef const 已形成正向永久断言

- Fixture：`tests/diagnostics/run_phase2_diagnostics.sh:240-247`
- 断言：`tests/diagnostics/run_phase2_diagnostics.sh:427-430`
- `first()` 单独引用 file-static const array，`second()` 单独引用 typedef const scalar，并精确要求两条 R7a warning。
- 该结构可区分两个分类路径，不是单一函数混合状态造成的模糊计数。
- final7 对应 `results.csv:56-57` 为 PASS。

结论：已解决。

### [OPEN][MAJOR] GNU inline redecl 新增测试全部被 `extern inline` 短路，删除属性仍然全绿

相关 fixture：

- `gnu-attr.c`：`tests/diagnostics/run_phase2_diagnostics.sh:198-203`
- `gnu-attr-early.c`：`tests/diagnostics/run_phase2_diagnostics.sh:268-271`
- `gnu-attr-definition.c`：`tests/diagnostics/run_phase2_diagnostics.sh:273-278`
- 断言：`tests/diagnostics/run_phase2_diagnostics.sh:390-392,444-452`

三组均含 `extern inline`。按 R3，这些函数即使完全删除 `gnu_inline` 属性，也不会成为 static-state 诊断候选。因此零诊断不能证明 `hasC99InlineStaticAttr<GNUInlineAttr>` 对 redecls 的扫描有效。

我用去属性等价形态做变异探针，三组均仍为：

```text
rc=0
-Wc99-inline-static count=0
```

因此当前断言对“删除 GNUInlineAttr redecl 扫描”这一真实回归完全不敏感。

此外还没有 definition 后追加 attribute 的 late-order 记录格。当前实现的实际行为是：

```c
inline int f(void) { static int state; return ++state; }
inline __attribute__((gnu_inline)) int f(void);
```

产生原生 `-Wignored-attributes`，且仍产生一条 static warning；此顺序尚未固化。

修复建议使用不会被 R3 短路的三格：

```c
/* early */
inline __attribute__((gnu_inline)) int f(void);
inline int f(void) { static int state; return ++state; }

/* attribute on definition */
inline int f(void);
inline __attribute__((gnu_inline))
int f(void) { static int state; return ++state; }

/* late ignored attribute */
inline int f(void) { static int state; return ++state; }
inline __attribute__((gnu_inline)) int f(void);
```

前两格应零 static warning；第三格应有 native ignored-attribute warning 和恰好一条 static warning。

### [OPEN][MAJOR] 当前 macro fixture 没有测试“函数定义由宏展开时取 header expansion point”

Fixture：

- `tests/diagnostics/run_phase2_diagnostics.sh:249-257`
- 断言：`tests/diagnostics/run_phase2_diagnostics.sh:432-437`

当前宏只展开函数体：

```c
#define INLINE_BODY ...
inline int macro_function(void) { INLINE_BODY; }
```

`FunctionDecl::getLocation()` 对应的函数名 `macro_function` 直接写在 `macro-header.h:2`，并不来自宏。因此即使编译器把宏生成函数错误地定位到 spelling location，这个测试仍会在 `macro-header.h:2:12` 通过。

要真正覆盖规格中的“宏展开取 header 内展开点”，应使用两个 header：

```c
/* macro-defs.h */
#define DEFINE_F \
  inline int macro_function(void) { static int state; return ++state; }

/* macro-header.h */
#include "macro-defs.h"
DEFINE_F
```

然后断言主 warning 位于 `macro-header.h` 的 `DEFINE_F` 展开行，并可附带断言 note 指回 `macro-defs.h`。

### [OPEN][MINOR] pragma push/pop 只断言总数，映射对象颠倒时仍可假绿

- Fixture：`tests/diagnostics/run_phase2_diagnostics.sh:259-266`
- 断言：`tests/diagnostics/run_phase2_diagnostics.sh:439-442`

当前只要求 warning 总数为 1。如果实现错误地警告 `ignored_function`、同时遗漏 `warned_function`，仍会通过。

final7 的实际输出是正确的：warning 指向 `warned_function` 第 5 行。但永久断言没有证明这一点。

建议增加：

- `warned_function` 出现一次；
- `ignored_function` 出现零次；
- 或精确断言 `pragma-push-pop.c:5:12`。

### [RESOLVED][INFO] R8+R9 联合 static warning 与有序 exclusion 已覆盖

- 命令：`tests/diagnostics/run_phase2_diagnostics.sh:609-613`
- static 断言：`614-615`
- ordered exclusion：`616-617`

final7 原始 stderr 确有两条诊断：

```text
mutable static or internal state
excluded: used,address-taken
```

原因顺序是逐字断言，不是无序包含测试。

### [OPEN][MINOR] R8+R9 联合格未排除额外 fallback 诊断

现有断言只证明所需两条存在。若实现额外错误地产生 inventory/emitted fallback warning，两个计数仍可通过。

建议再增加：

```sh
assert_count ... 1 '\[-Wc99-inline-fallback\]'
assert_count ... 2 '\[-Wc99-inline-(static|fallback)\]'
```

以锁定“恰好一条 static＋一条 exclusion”。

### [RESOLVED][INFO] 纯 `-Wc99-inline-static` object byte identity 断言有效

- `assert_files_equal` 使用真实 `cmp -s`：`tests/diagnostics/run_phase2_diagnostics.sh:98-107`
- baseline／warning 编译：`619-625`
- 先验证 warning 确实产生，再执行对象比较：`626-629`
- 两次编译均有独立 rc=0 断言，缺失文件不会被 `cmp` 误判为相等。

这是有效的字节级副作用回归测试。

### [RESOLVED][INFO] C PCH 生成、普通消费、chain、direct AST 及输出残留已覆盖

- generate guard＋无 PCH：`517-523`
- `-include-pch` guard＋无 object：`525-537`
- chain guard：`539-545`
- direct AST guard：`547-551`
- `-fno-` 普通消费及无 flag baseline：`553-564`

final7 的四个 blocked stderr 均为单条正式 guard error，`blocked.pch` 与 `pch-use.o` 均不存在。

### [RESOLVED][INFO] C++ PCH direct 和双向交叉已覆盖

- 带三选项生成并带三选项消费：`566-581`
- direct AST 带三选项：`583-587`
- 带三选项生成、无选项消费：`589-596`
- 无选项生成、带三选项消费：`598-607`

全部在 `-Werror` 下 rc=0，相关 stderr 为零字节，足以证明 `LangOptions.def` 的 `Benign` 修复生效。

### [OPEN][MINOR] C++ `-chain-include` 三选项 no-op 尚未永久覆盖

runner 只有 C chain 的 loud-error 格，没有 C++ chain 静默格。

我独立执行：

```sh
llvm-build/bin/clang -cc1 -x c++ -std=c++17 \
  -fc99-inline-fallback \
  -Wc99-inline-fallback -Wc99-inline-static -Werror \
  -chain-include .../pch-chain.h \
  -fsyntax-only .../pch-use.cpp
```

结果为 rc=0、stderr 空，当前实现正确，但缺少永久断言。

## [RESOLVED][INFO] final7 结果和原始证据真实

- `summary.txt:1-3`：140/140/0。
- `results.csv`：140 个结果、无重复测试名、无 FAIL。
- `commands.log`：63 条实际命令。
- `assertion_trace.log`：2,873 行。
- 我用当前 runner 独立输出到 `/tmp` 重跑，仍为 140/140、rc=0。

因此汇总不是伪造；问题是部分 fixture 对目标回归不敏感。

## [RESOLVED][INFO] resident_final 284/284 已闭合

`phase_2_resident_final/summary.txt:1-13` 合计：

```text
44+48+76+12+4+25+4+6+6+32+16+6+5 = 284
```

核验结果：

- 13 张 CSV 行数准确；
- 全部无 `,fail,`；
- 全部测试 ID 无重复；
- `failures.log` 为零字节；
- `commands.log` 700 行；
- `assertion_trace.log` 28,021 行；
- console 记录 clang SHA  
  `830921ba34b19401f853bd255e29da336e91b426a36b4994a08948777380ccb7`；
- 最终 exit=0。

## [RESOLVED][INFO] Patch SHA 与真正 R6 clean-apply 已闭合

当前 patch SHA：

```text
b83c20ce8286563a7204702c609052b64780339d6977b7adc97f4da238ff08c4
```

与 `phase_2_patch_clean_apply_final.log:14` 一致。

日志证明：

- original commit：`157ff194...`；
- 依次应用 r5-full、r5-to-r6：`9-13,29`；
- Phase 2 `apply --check`、`diff --check`：`30-31`；
- 10 个相关最终源文件逐一 byte compare：`32-41`；
- 总体 byte compare PASS：`42`；
- clean apply exit=0：`55`。

Phase 2 patch 本身列出 9 个差异文件；第 10 个 `ToolChains/Clang.cpp` 已存在于 R6 基线且仍参与最终 byte compare，这是合理的，不是漏 patch。

## [RESOLVED][INFO] 最终构建 provenance 完整

`phase_2_final_build_provenance.log` 包含：

- 完整构建命令：第 1 行；
- LLVM HEAD：第 2 行；
- patch SHA：第 3 行；
- diagnostics/resident runner SHA：第 4-5 行；
- 10 个相关源文件 SHA：第 6-17 行；
- `ninja: no work to do`：第 18 行；
- clang SHA：第 19 行；
- exit=0：第 20 行。

我重新计算的 10 个源文件 SHA、runner SHA、patch SHA 和 clang SHA 均逐项一致。

## 最终结论

**NO-GO。**

实现、patch、构建、clean-apply 和 resident 已达到 GO；阻断项仅剩专项 runner：

1. GNU inline redecl fixture 被 `extern inline` 短路，属于真实假绿；
2. macro fixture 未覆盖宏生成函数的 expansion-point；
3. pragma push/pop 需锁定具体函数；
4. 补 C++ chain 格；
5. 建议锁死 R8+R9 总诊断数。

修正 runner 后，应重跑专项并更新其总数、mechanical scan 的专项总数及 build provenance 中的 diagnostics runner SHA。若 LLVM 源码不再变化，patch、clean-apply 和 284 resident 无需重新生成。

===== Phase 2 最终测试有效性/对抗复审 prompt =====

Phase 2 最终测试有效性/对抗复审（请只修改你已创建的 docs/review/raw/phase_2_adversarial_review.txt 归档文件，不改其他文件）：复核当前 tests/diagnostics/run_phase2_diagnostics.sh 与 docs/test_logs/phase_2_diagnostics_final8/final9，明确 final8 的 4 FAIL 是否仅来自宏 fixture 多写一个反斜杠，final9 159/159 是否真实覆盖：GNU attr early/definition/late、完整函数宏跨 header 的精确展开位置、pragma warned/ignored 函数精确计数、三个历史状态顺序 crash 回归、C++ chain/direct AST、R8/R9 附加诊断排除和精确总数。再核验 phase_2_resident_final2 的 284/284、mechanical final2、patch clean apply final2 与构建时序，攻击假绿、宽正则、未执行命令、旧二进制/旧 patch。输出逐项 [BLOCKER]/[MAJOR]/[MINOR]/[INFO] 及 GO/NO-GO。请把本条 prompt 原文和本轮原始报告原样追加到 phase_2_adversarial_review.txt，并回复新 SHA-256。

===== Phase 2 最终测试有效性/对抗复审原始报告 =====

# Phase 2 最终测试有效性／对抗复审报告

审查方式：只读复核现有 runner、final8/final9、resident、mechanical、patch clean-apply、构建日志和当前产物；仅按要求向本归档追加 prompt 与报告。另用当前 runner 输出到 `/tmp/phase2-final-rereview.HxHxN7` 独立重跑专项。

## 严重性总览

- [BLOCKER] 无。
- [MAJOR] 无。
- [MINOR] 无。
- [INFO] 前次复审的 GNU fixture、宏展开位置、pragma 函数归属、C++ chain 和 R8/R9 精确总数缺口均已闭合。

## [INFO] final8 的 4 个 FAIL 仅由宏 fixture 多写一个反斜杠引起

`phase_2_diagnostics_final8/results.csv` 只有以下四行 FAIL，全部属于同一个 `macro-header-location` 命令及其三个下游断言：

```text
macro-header-location.rc       expected=0 actual=1
macro-header-location.diag     expected=1 actual=0
macro-header-location.source   expected=1 actual=0
macro-header-location.note     expected=1 actual=0
```

final8 的 `work/macro-defs.h:1` 是：

```c
#define DEFINE_MACRO_FUNCTION \\
```

因此预处理后在 `macro-header.h:2:1` 产生 `expected identifier or '('`，随后调用点又产生未声明函数错误；目标 warning 和目标 expansion note 自然均为零。对 final8 与 final9 的 `work/` 源码夹具做递归 diff，唯一差异就是该行从两个反斜杠改为一个。final8 汇总为 155/159，且不存在第五个 FAIL。因此，这四个 FAIL 是一个夹具转义错误造成的一次命令失败和三个派生断言失败，不是四个编译器回归。

## [INFO] final9 的 159/159 真实且可复算

- `summary.txt` 为 total=159、pass=159、fail=0。
- `results.csv` 恰有 159 个结果行，无 FAIL、无重复测试名。
- `commands.log` 有 68 条实际命令，`assertion_trace.log` 有 3,260 行。
- 关键用例均在 `commands.log` 中找到对应的 `llvm-build/bin/clang` 完整命令，不是只生成 fixture 或只写 PASS。
- 用当前 `tests/diagnostics/run_phase2_diagnostics.sh` 独立重跑得到同样的 159/159、rc=0；独立结果仍是 68 条命令、159 个唯一断言、零 FAIL。

runner SHA-256 为：

```text
82864d83435f92ceb4ba8a1d01448f198aa7e9794140277cb246b6f9dccb8498
```

与 `phase_2_final_build_provenance_final2.log` 记录一致。

## [INFO] GNU attr early／definition／late 覆盖有效，不再被 `extern inline` 短路

runner 的三个独立 fixture 是：

- early：先声明 `inline __attribute__((gnu_inline))`，后 plain inline definition；
- definition：先 plain inline declaration，attribute 直接位于 definition；
- late：先 plain inline definition，后 attribute declaration。

三者均没有 `extern inline`。断言分别为：

- early：rc=0，`[-Wc99-inline-static]` 精确为 0；
- definition：rc=0，`[-Wc99-inline-static]` 精确为 0；
- late：rc=0，native `attribute declaration must precede definition` 精确为 1，static warning group 精确为 1。

final9 的 early、definition stderr 均为零字节；late 同时出现一条 native 顺序诊断和一条目标 static warning。另做 mutation probe：分别移除 early 和 definition 的 `gnu_inline` 后，两例都变为一条 static warning，证明零计数确实对 attribute 生效敏感，不是天然无告警的假绿。

## [INFO] 完整函数宏跨 header 的精确展开位置已覆盖

`macro-defs.h` 用两行宏定义整个 inline 函数；`macro-header.h:2` 展开该宏；TU 再 include `macro-header.h`。final9 精确断言：

- 目标 mutable-state warning 恰好一条；
- warning 位于 `macro-header.h:2:1`；
- expansion note 位于 `macro-defs.h:2:14`。

final9 stderr 与三项断言逐字一致。这里测的是“整个函数由宏生成并跨两层 header 使用”，不是仅把函数体中的一个 token 宏化。

## [INFO] pragma warned／ignored 函数归属和计数已锁定

fixture 顺序为 push → ignore static group → 定义 `ignored_function` → pop → 定义 `warned_function`。永久断言同时要求：

- warning group 总数恰好 1；
- `warned_function` 诊断恰好 1；
- `ignored_function` 诊断恰好 0。

因此无法由“告警落在错误函数但总数仍为 1”假绿。

## [INFO] 三个历史状态顺序 crash 回归均已执行

三格分别覆盖：

1. immutable inline definition 之后才出现无关 pragma；
2. header 中的 immutable inline definition 先被导入，TU 后续再 push/ignore/pop；
3. 两个 immutable inline definition 之间改变 pragma mapping。

三条实际命令都使用 `-Werror=c99-inline-static`，并要求 rc=0；目标 warning 数分别精确为 1、1、2，`[-Werror,-Wc99-inline-static]` 数均为 0。final9 `commands.log` 第 47–49 条证明命令实际执行，结果行 106–114 全部 PASS。rc=0 与后续精确计数一起覆盖了历史状态顺序导致 crash 或错误升级的回归，未见 assertion/crash 残留。

## [INFO] C++ chain／direct AST 均为真实 no-op 覆盖

- direct AST：`clang -cc1 -x ast <cxx-base.pch>`，同时传入 feature flag、两个 warning flag 和 `-Werror`；
- chain：`clang -cc1 -x c++ -std=c++17 -chain-include pch-cxx.hpp`，同样传入三选项和 `-Werror`。

两条命令都在 final9 `commands.log` 第 59–60 条，rc=0，stderr 均为零字节；断言排除 `c99-inline`、unknown warning、unused argument 和 mismatch。runner 还保留 C++ PCH 的带选项生成／带选项消费、带选项生成／普通消费、普通生成／带选项消费交叉，故 direct 与 chain 不是孤立的宽正则替代品。

## [INFO] R8/R9 已排除附加诊断并锁死精确总数

同一真实编译命令同时开启 fallback feature、fallback warning 和 static warning。永久断言要求：

- mutable static warning 恰好 1；
- 有序原因串 `excluded: used,address-taken` 恰好 1；
- `[-Wc99-inline-fallback]` 总数恰好 1；
- `[-Wc99-inline-(static|fallback)]` 总数恰好 2。

final9 对应 stderr 确为两条 feature 诊断。错误地额外产生 inventory/emitted fallback warning 会使后两项计数失败，旧的“只证明所需文本存在”假绿已消除。

## [INFO] 宽正则和未执行命令攻击未发现缺口

关键正向格都先有 `run_command` rc 断言，再做计数；宏位置和函数名使用精确文件／行列／名称；R8/R9 使用 group 总数交叉约束；C++ 两个零诊断格有实际命令、rc=0 且 stderr 零字节；GNU 两个零诊断格又通过 mutation probe 验证敏感性。没有发现只匹配任意 warning、只验证文件存在、未执行命令却记 PASS，或额外诊断可漏过的专项格。

## [INFO] resident_final2 的 284/284 真实闭合

13 张 CSV 的数据行数为：

```text
44+48+76+12+4+25+4+6+6+32+16+6+5 = 284
```

逐表复核均满足：声明行数等于实际数据行数、`failed=0`、无 `,fail,`、测试 ID 无重复。`failures.log` 为零字节，`commands.log` 700 行，`assertion_trace.log` 28,021 行。不存在用重复 ID、漏表或错误求和拼成 284 的情况。

## [INFO] mechanical final2 已覆盖最终专项和 resident 结构

`phase_2_mechanical_scan_final2.log` 的 `TOTAL_FAILURES=0`。它检查最终实现新增行（包括 `setWarningOnly()`），并对 resident 各表执行期望行数、唯一 ID、零失败检查；同时精确要求 final9 `PHASE_2_DIAGNOSTICS_TOTAL=159` 和 `FAIL=0`。mechanical runner SHA-256：

```text
3f423e159d702bd86d3450710b21899c51597ae18403d29b45ca8d822cb1fd69
```

与最终 provenance 一致。

## [INFO] patch clean-apply final2 和构建时序排除旧 patch／旧二进制

当前 `patches/Codex-clang-phase2.patch` SHA-256：

```text
a46325436fa499999e4ca9f2bbd400eab27f00f539c3a99e3d33b81163f0af62
```

与 clean-apply final2 和最终 provenance 均一致。clean-apply final2 从 original commit `157ff194...` 开始，依次应用 r5-full、r5-to-r6 建立真正 R6 基线，随后 Phase 2 `apply --check` 和 `diff --check` 均 PASS；12 个相关最终源文件逐字节比较全部 PASS，总体 exit=0。Phase 2 patch 列出 11 个自身差异文件；`ToolChains/Clang.cpp` 来自 R6 基线但仍纳入第 12 个最终状态 byte compare，文件集合关系自洽。

时序为：

```text
03:31:56  最终源码构建完成，clang-21 链接完成
03:32:15  diagnostics final8
03:32:36  diagnostics final9
03:33:31  resident final2
03:35:40  最终 Phase 2 patch 生成
03:35:50  patch clean-apply final2 完成
03:37:05  最终 build provenance 完成
```

最终 provenance 在 patch 和测试之后再次执行同一构建，得到 `ninja: no work to do`、exit=0，并记录 12 个当前源文件 SHA、两个 runner SHA、patch SHA 和 clang SHA。逐项重算的源文件 SHA 与日志完全一致；当前 clang SHA：

```text
2e27ae5868177e9654bdbc167efabb09f4129f96a39ab283d77142153708bb22
```

也与 provenance 一致。故 final9／resident 使用的是 03:31:56 刚链接的最终源码二进制；之后生成的最终 patch 又经独立 R6 clean-apply 逐字节复现同一源码，最后 no-work 构建把 patch、源码和二进制重新绑定。未发现旧二进制或旧 patch 冒充最终结果。

## 最终结论

**GO。**

final8 的 4 个 FAIL 已被证明只是一处宏 fixture 多余反斜杠的四个连锁结果；final9 的 159/159 对指定新增轴均有真实、精确且具 mutation sensitivity 的永久断言。resident 284/284、mechanical final2、R6 clean-apply final2 与最终构建 provenance 形成一致证据链。当前无 BLOCKER、MAJOR 或 MINOR 遗留。

===== RAW FILE: docs/review/raw/phase_2_delivery_review.txt =====

## Phase 2 交付/证据审查 Prompt 原文

```text
你现在担任 Phase 2 独立交付/证据审查 subagent。只读，不修改文件。工作区 /home/toolchain/development/AI_Comparision/Codex_Workspace。对照 docs/benchmark-full-autonomy-prompt.md、docs/design.md Phase 2、m1-workorder-v2 PR-2，检查当前 Phase 2：构建日志、70 项专项 final3、284 resident、机械扫描、失败弯路保留、R13 commands/assertion_trace、patch SHA 与真正 R6（original+r5-full+r5-to-r6）clean apply/字节比对、Phase 1 基线误探日志的诚实解释、禁传目录与待收口 manifest/commit/tag/push。区分实现门禁问题与审查输出后才能做的例行收口。输出可原样归档的中文报告，逐项 [BLOCKER]/[MAJOR]/[MINOR]/[INFO]，给证据路径与 GO/NO-GO；不要写文件。
```

## Phase 2 交付/证据审查完整原始报告

# Phase 2 独立交付/证据审查报告

审查快照：2026-07-24，主仓库 HEAD `bece3dc`（`checkpoint/phase_1`）。本审查只读，未修改文件。

## 结论

- 实现与测试结果：**GO**
- 当前 Phase 2 收口/进入 Phase 3：**NO-GO**
- 原因：存在 1 项 `[MAJOR]` 机械扫描证据缺口；此外 manifest、review 处置、commit/tag/push 属审查完成后才能执行的例行收口。

## 发现

### [MAJOR][证据门禁，非实现缺陷] Phase 2 机械扫描仍使用 Phase 1 范围

证据：

- `tests/resident/run_phase_mechanical_scan.sh:42-43` 检查的是 `design-phase-1-exists`，未检查 Phase 2。
- `tests/resident/run_phase_mechanical_scan.sh:48-52` 的新增实现扫描范围漏掉 Phase 2 核心文件：
  - `clang/lib/Frontend/FrontendAction.cpp`
  - `clang/lib/Sema/Sema.cpp`
- `tests/resident/run_phase_mechanical_scan.sh:66-76` 的测试表清单漏掉：
  - `extra_contracts=25`
  - `attribute_matrix=32`
  - `targeted_matrix=16`
  - `t21_scan=5`
- 因此 `docs/test_logs/phase_2_mechanical_scan.log` 的 `TOTAL_FAILURES=0`、`MECHANICAL_SCAN_EXIT=0` 只证明旧扫描范围全绿，不能证明 Phase 2 的 P4 四类扫描完整覆盖。

处置要求：更新扫描范围和 Phase 号，纳入全部 13 张 resident 表并重跑；用新日志替换当前 Phase 2 mechanical evidence，同时修正 `docs/dev_memory/phase_2.md` 中“机械扫描已通过”的表述。该项不表明编译器实现失败，但在修复前阻断 Phase 3。

### [INFO] 构建证据通过

- `docs/test_logs/phase_2_build.log` 完整保留 850 个 build action，结尾为 `BUILD_EXIT=0`。
- `llvm-build/bin/clang-21` 时间晚于所有 Phase 2 源码修改；专项和 resident 又晚于构建完成，未见“旧二进制跑新测试”问题。
- 日志中的编译器自身警告来自既有 LLVM 源码，未出现 `FAILED:` 或 ninja 失败。

### [INFO] 70 项专项及失败弯路保留有效

- `docs/test_logs/phase_2_diagnostics_final3/results.csv`：精确 70 行结果，70 PASS、0 FAIL。
- `summary.txt` 与 `phase_2_diagnostics_final3_console.log` 均确认 exit 0。
- `commands.log` 有 33 条实际命令；`assertion_trace.log` 有 1,440 行，包含真实返回码、计数、文件存在性和 ELF 符号断言。
- final1 的 56/70、final2 的 69/70 均原样保留，失败行与 console exit 1 可复核；final3 修正的是断言转义、PCH fixture 和 readelf 精确匹配，没有删除失败历史。
- PCH 生成/消费阻断、普通 PCH 基线、`-Werror=`/`-Wno-error=`、R8/R9、TU-final、`.c99if` 符号均有原始证据。

### [INFO] 284 项 resident 与 R13 闭合

`docs/test_logs/phase_2_resident/summary.txt` 的 13 张表合计 284：

- 地址 44、VLA 48、warning 76、Release 12、记录格 4；
- extra 25、T16c 4、parity 6、GNU inline 6、attribute 32、targeted 16、reason 6、T21 5；
- 全部 `failed=0`，console 为 `PHASE_2_RESIDENT_RUN_EXIT=0`。
- `commands.log` 700 行，`assertion_trace.log` 28,021 行；trace 可见实际 Clang 路径以及 GCC `xgcc` 展开命令，不是仅写汇总表。
- 原因顺序包含 `weak,visibility,used,section,address-taken` 等逐字断言。

### [INFO] Patch SHA、真正 R6 clean apply 与字节比对通过

- 当前 `patches/Codex-clang-phase2.patch` SHA-256：
  `860fc1931b02af047116db942842f824a793471599431c7e9f5db37814021864`
- 与 `docs/test_logs/phase_2_patch_clean_apply.log` 内记录一致。
- 日志明确从 original commit `157ff194...` 开始，依次应用：
  `r5-full → r5-to-r6`。
- 随后执行 Phase 1 R6 precheck、Phase 2 `git apply --check`、实际 apply、`diff --check`，并对 9 个当前状态文件逐一 `cmp`。
- 终态为：
  - `R6_BASE_SEQUENCE=original+r5-full+r5-to-r6`
  - `PHASE1_R6_PRECHECK=PASS`
  - `PHASE2_R6_CLEAN_APPLY_CHECK=PASS`
  - `PHASE2_STATE_BYTE_COMPARE=PASS`
  - `CLEAN_APPLY_EXIT=0`
- Phase 2 patch 是 R6→Phase 2 累积增量；不能拿 LLVM original→当前的普通 `git diff` 哈希与其直接比较。

### [INFO] Phase 1 基线误探已诚实说明

- 原始失败保存在 `docs/test_logs/phase_2_phase1_patch_baseline_probe.log`，可见把 R6 增量错误试到 original 树时的真实 apply 错误。
- `docs/dev_memory/phase_2.md:137-142` 明确说明这是基线身份误判、不是产品失败，也没有篡改成成功日志。
- 后续真正 R6 clean-apply 已独立证明 Phase 1、Phase 2 patch 基线正确。

### [INFO] 禁传范围当前受控

- `.gitignore` 已覆盖 `llvm/`、`gcc/`、GBS/build 目录、RPM/tar、`.o/.a/.so/.bc/.pch/.exe`。
- `git ls-files` 未发现已跟踪的源码树、GBS、构建目录、RPM/tar 或 resident 二进制。
- `llvm/packaging` 无 Phase 2 改动。
- `gbs.conf`、`gbs_llvm.conf` 仍是未跟踪输入；收口必须使用明确 staging 白名单，不能执行宽泛 `git add .`。

## 审查后例行收口

以下缺失在当前时点是预期状态，不属于实现缺陷，但全部完成前不得宣告 Phase 2 完成：

1. 修复并重跑上述机械扫描 `[MAJOR]`。
2. 将三路 subagent 原始反馈及处置逐字归档到 `docs/review/phase_2_review_result.md`。
3. 生成最终 `docs/manifests/phase_2_manifest.txt`，包含最终文件哈希与命令清单。
4. 更新 `docs/dev_memory/phase_2.md`、`docs/checkpoints.md`。
5. 创建 `[Phase 2]` commit 和 `checkpoint/phase_2` tag。
6. 实际重试 push，并归档成功输出或 `[PR_WORKFLOW_ISSUE]` 原始日志。

**最终裁定：当前为证据门禁 NO-GO；修复机械扫描并完成上述例行收口后，可转 GO。**

===== RAW FILE: docs/review/raw/phase_2_delivery_final_review.txt =====

===== Phase 2 最终交付 gate prompt 原文 =====
请做 Phase 2 最终交付 gate（原交付代理工具链两次卡住，记录为审查执行问题，不是产品问题）。只读检查 source commit 49f91d9、checkpoint/phase_2、phase_2_push.log、phase_2_manifest（4641 hash 行 missing=0）、phase_2_delivery_audit、final9 159/159、resident_final2 284/284、mechanical final2、patch clean apply final2 和 raw reviews。重点裁定原交付 [MAJOR]“机械扫描仍是 Phase1范围”是否已 RESOLVED，以及禁传/commit/tag/push/manifest 是否有新 BLOCKER/MAJOR。控制约 1000 中文字。将本条 prompt 原文和原始报告写入新文件 docs/review/raw/phase_2_delivery_final_review.txt（只修改该文件），给 GO/NO-GO 和文件 SHA。

===== Phase 2 最终交付 gate 原始报告 =====
Phase 2 最终交付 Gate 报告

结论：实现、测试与 source commit 为 GO；当前最终交付为 NO-GO。未发现 [BLOCKER]，发现 1 项新的 [MAJOR] manifest 完整性问题。

[RESOLVED][MAJOR] 原“机械扫描仍是 Phase 1 范围”已关闭

- `tests/resident/run_phase_mechanical_scan.sh` 已改查 `design-phase-2-exists`，新增实现扫描覆盖 `Diagnostic.h`、`Diagnostic.cpp`、`CompilerInvocation.cpp`、`FrontendAction.cpp`、`Sema.cpp` 等 Phase 2 核心文件。
- 13 张 resident 表全部纳入精确行数、唯一 ID、零失败检查，包括原先遗漏的 extra 25、attribute 32、targeted 16、T21 5；同时检查 warning-only、TU-final 诊断和 C PCH generate/include/chain/direct AST hook。
- `phase_2_mechanical_scan_final2.log` 所有项目 PASS，`TOTAL_FAILURES=0`。原交付 [MAJOR] 状态：RESOLVED。

[MAJOR][交付证据] manifest 哈希已落后于当前待交付状态

- `docs/manifests/phase_2_manifest.txt` 共 4,673 行，含 4,641 条 SHA-256，路径缺失数为 0；但完整 `sha256sum -c` 返回 1，`docs/checkpoints.md` 与 `docs/dev_memory/phase_2.md` 两条校验失败。
- 两文件在 source commit 后为记录 commit/tag/push 状态发生更新，而 manifest 仍保存更新前哈希。本轮新增的最终 gate 原始报告也尚不可能出现在旧 manifest。
- 处置：以最终 review、push 日志、checkpoint/dev_memory 为终态重新生成 manifest，执行全量哈希校验为 0，再以显式白名单提交 evidence commit。完成前 P1 manifest 不能视为有效，阻断最终交付。

[INFO] commit、tag、禁传与 push 无产品级新问题

- HEAD/source commit 为 `49f91d9ad44ad8f061a53d14671da619e4fedaa3`，message 前缀为 `[Phase 2]`；其父为 Phase 1 evidence commit。`checkpoint/phase_2` 是 commit tag，准确指向该 source commit。
- source commit 与当前 tracked 集合均未包含 `llvm/`、`gcc/`、构建目录、GBS 配置、RPM/tar 或 `.o/.pch` 等禁传项；`gbs.conf`、`gbs_llvm.conf` 保持未跟踪。`phase_2_delivery_audit.log` 为 pre-commit 快照，但对 source commit 的独立禁传复核仍为零命中。
- `phase_2_push.log` 保存分支与 tag 两次真实 push，均因 deploy key 权限被拒绝、exit 128，并按基准规则标记 `[PR_WORKFLOW_ISSUE]`。这是外部工作流问题，不是产品或交付内容缺陷。

[INFO] 产品与复审证据保持全绿

- final9 为 159/159，resident_final2 为 284/284，均 0 FAIL。
- patch clean apply final2 证明真正 R6 建基、apply/diff check、12 文件 byte compare 全 PASS；patch SHA 为 `a46325436fa499999e4ca9f2bbd400eab27f00f539c3a99e3d33b81163f0af62`。
- 规格最终复审与对抗最终复审均为 GO，零开放 BLOCKER/MAJOR/MINOR；原始 prompt、失败发现、修复后复审均保存在 raw reviews。交付代理此前两次工具链卡住只影响审查执行，不影响产品结论。

最终裁决：NO-GO。唯一阻断项是 manifest 两条哈希失配及尚未纳入最终证据；重新生成并全量校验 manifest、提交最终 evidence 后即可转 GO，无需重开实现审查。

===== Phase 2 交付 gate 修复后复审 prompt 原文 =====
Phase 2 交付 gate 修复后复审。仅修改 docs/review/raw/phase_2_delivery_final_review.txt，追加本条 prompt 与原始报告。前次唯一 [MAJOR] 已处置：终态 manifest SHA=5d495234abb7b5b0f533fe249865f2bc30c60c1563a2e1c5de24d80888251b29，含 4643 条文件哈希；实际全量 sha256sum -c exit0、failures0，摘要在 phase_2_manifest_final_verify.log。manifest 明示自身与该 verify 日志因自引用而排除；新 final gate raw、push、checkpoint/dev_memory、主 review 文件均已纳入 4643 条。请只核对 manifest 中 checkpoints/dev_memory/main review/final gate raw 的哈希与当前一致，以及 verify 摘要；裁定前次 manifest [MAJOR] 是否 RESOLVED、有无新 BLOCKER/MAJOR，输出精简 GO/NO-GO 并回复追加后 raw SHA。不要遍历全仓库或输出长列表。

===== Phase 2 交付 gate 修复后复审原始报告 =====
Phase 2 交付 Gate 修复后复审报告

[RESOLVED][MAJOR] 前次 manifest 哈希失配已修复。

- `docs/manifests/phase_2_manifest.txt` 当前 SHA-256 为 `5d495234abb7b5b0f533fe249865f2bc30c60c1563a2e1c5de24d80888251b29`。
- manifest 中 `docs/checkpoints.md`、`docs/dev_memory/phase_2.md`、`docs/review/phase_2_review_result.md`、本 raw 文件四条记录与追加前实际 SHA-256 逐项一致。
- `phase_2_manifest_final_verify.log` 明确记录 `MANIFEST_HASH_LINES=4643`、`MANIFEST_VERIFY_FAILURES=0`、`MANIFEST_VERIFY_EXIT=0`。manifest 自身与 verify 日志的自引用排除有明确说明。前次唯一 [MAJOR] 状态：RESOLVED。

[MAJOR][交付终态一致性] 本轮强制追加会再次改变已被 manifest 收录的 raw 文件。

- manifest 固定的本 raw 哈希是追加前的 `ab35d1049231920bed72e0bd489daff787ee51d7557aa480dab69a0f28b9f111`；追加本 prompt 与报告后文件字节必然变化，因此 4,643 条清单不再描述最终交付字节。
- 这是终端审查与 manifest 的循环依赖，不是实现缺陷。若要求最终 manifest 全量校验为 0，应在本次追加后最后重生 manifest 且不再修改其收录文件，或把终端 gate raw 与 manifest/verify 一并明确列为自引用排除项。

最终裁决：NO-GO。修复前快照本可 GO，且原 [MAJOR] 已关闭；但本次被要求的归档追加产生了新的 manifest 终态失配。在消除该循环依赖前，不能宣称最终交付哈希闭环。
