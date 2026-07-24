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
- 交付/证据初审：NO-GO 的唯一 `[MAJOR]` 已修；待 manifest、commit、
  tag、push 完成后由原代理作最终裁定。

逐字归档当前哈希：

```text
626894d2d2322a82839b2ab696a3a120fa7b27d19be2f56f546769df3bd5c594  docs/review/raw/phase_2_spec_review.txt
359cc31918f09d568eb6b00431a9f4f5e518c393495afe42f3600953f0eeb0fd  docs/review/raw/phase_2_adversarial_review.txt
f5dd26cdf388b7771de6136a767300fdc91ca77f068d00767d0dba4bc6fd0c24  docs/review/raw/phase_2_delivery_review.txt
```
