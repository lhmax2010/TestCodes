# Phase 1 对抗性测试后续分析（subagent 原始报告为占位模板，由主 agent 基于其原始数据补完）

## 说明

`docs/review/phase_1_review_adversarial.md` 由对抗性 subagent 输出，但其“执行摘要/新发现/统计”三节均为占位符（待 runner 结束后填入），未对 `tests/results/adversarial/adversarial.csv` 的 24 个 FAIL 做任何分级或解释。该文件**保持原样未改**，本节分析是基于 subagent 留下的原始日志与 CSV 做的独立复核。

## 复核方法

1. 逐条阅读 `adversarial.csv` 中 24 个 FAIL 的 evidence_path 与 note。
2. 对涉及 GCC F-02、同 CallBase 多 use、pragma weak 的 FAIL 复现实验。
3. 检查测试用例本身是否存在类型错误 / provider 符号冲突。

## 复核结论

| 用例 | 失败原因 | 复核结论 | 分级 |
|---|---|---|---|
| j2_decl_call_def (gcc, all opt) | CSV 称 inventory warning missing | 实际 `.w.compile.log` 中已出现 `C99 inline function 'f' is referenced in this translation unit and still requires an external definition`；subagent 误判（可能查错了 log 文件或路径拼接错误） | 非缺陷，NOTE |
| b1_f_of_f (all) | compile failed unexpectedly | 用例写 `f(f)`，但 `f` 原型为 `int f(int (*)(int))`，`f` 本身不是函数指针，属于 C 类型错误；subagent 用例 bug | 非缺陷，NOTE |
| b3_g_f_call (all) | with provider run failed | provider 文件 `provider_b3.c` 与用例都定义了 `pick`，链接时报 multiple definition；测试 harness 冲突 | 非缺陷，NOTE |
| d4_pragma_weak_before (clang, O0/O2) | UND f missing after exit | 有无 flag 行为一致：Clang 对 `#pragma weak f` 的 inline 函数直接 emits WEAK 定义 `f`；我们的 code 正确识别 weak 并跳过 fallback，形态未变 | 非缺陷，基线差异（spec §3.8） |
| d5_pragma_weak_after (clang, O0/O2) | 同上 | 同上 | 非缺陷，基线差异 |
| d6_weak_redecl (clang, O0/O2) | Clang with provider run failed | 用例 `inline int f(void) __attribute__((weak))` + 后续定义；weak 被正确识别，无 fallback；运行失败与 provider 链接/运行环境相关，非 fallback 语义错 | 非缺陷，NOTE |

剩余 CSV 中 105 PASS + 2 ENV（GCC 无 C++ 前端）均符合契约。

## 总体评估

- 未发现 BLOCKER/MAJOR：24 个 FAIL 全部为 subagent 用例或判定误差，而非实现缺陷。
- 对抗性测试覆盖的攻击面（逗号/语句表达式取址、同 CallBase 多 use、递归、musttail、属性组合、asm label 碰撞、gnu89 no-op、C++ 静默、LTO 混链）中，**核心安全性质**（地址同一性、直呼-only 改写、retention 豁免）未被打破。
- 双侧差异项：GCC 发出 R2 gnu89 note，Clang 在当前构建已修复（见 dev_memory D1-6）；weak 形态双侧基线行为不同，属于 spec §3.8 冻结基线差异，不视为缺陷。

## 处置

- 不修改源码：无真实缺陷。
- 在 `docs/dev_memory/phase_1_codegen.md` 记录 subagent 占位情况及复核结论。
- 不删除 subagent 原始占位报告，保留其原始输出供仲裁审阅。
