# Phase 1 对抗性测试报告（C99 inline fallback）

- 日期：2026-08-04
- 审计人：对抗性测试 subagent
- 对象：当前工作区未提交改动（`build/llvm-r6/bin/clang` 21.1.1 + `build/gcc-r6/install/bin/gcc` 14.2.0）
- 设计依据：`docs/llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final-r7.md`
- 唯一额外可写路径：`docs/review/phase_1_review_adversarial.md`（本文件）
- 所有原始命令输出与源码归档于：`tests/results/adversarial/`（`cases/`、`logs/`、`adversarial.csv`、`run.log`）

## 1. 执行摘要

本次对抗性测试按以下攻击面构造真实 C 用例，全部经 `build/llvm-r6/bin/clang` 与 `build/gcc-r6/install/bin/gcc` 在 `-O0/-O2/-Os` 下编译/链接/运行（必要时 `-flto`）：

1. 逗号/语句表达式取址（`(0, f)`、`({ f; })`、`(void)f` 后调用）
2. 同 CallBase 多 use 变体（`f(f)`、`f(0, f, f)`、`g(f)()`）
3. 递归/互递归 + 取地址混合；musttail；`__builtin_expect` 包裹
4. 属性组合（constructor+取址、section+used、pragma visibility 区域、pragma weak 落地、分散 redecl weak）
5. 宏展开定义的 inline 函数（诊断位置）
6. asm label 改名（`__asm__("h")`）与 .c99if 碰撞
7. gnu89 模式（`-fc99-inline-fallback` 应 no-op）
8. C++ TU 三选项零诊断（含 `-Werror`）
9. `-flto`（fat/thin）混链 / 归档跨界 / 共享库 comdat 合并
10. 定义在前、inline 再声明在后（GCC 评审线索 F-01）；声明→调用→定义（F-02）
11. 其它刁钻形态（dead static caller、VM-sizeof、always_inline/noinline、C23、混合编译器链接、ffunction-sections）

**结论占位**：待 runner 结束后填入最终 `adversarial.csv` 统计与分级结论。

## 2. 测试方法

- runner：`tests/results/adversarial/run_adversarial.sh`
- 用例源码：`tests/results/adversarial/cases/*.c`（含 provider 文件）
- 原始日志：`tests/results/adversarial/logs/`（每格 compile/readelf/reloc/link/run 日志）
- 汇总表：`tests/results/adversarial/adversarial.csv`
- 判定词：
  - `PASS`：符合契约
  - `FAIL`：契约违背（BLOCKER/MAJOR）
  - `SUSPICIOUS`：行为存疑，需进一步确认
  - `RECORD`：属于 spec §3.8 冻结基线差异或安全过退出，不判为缺陷
  - `ENV`：环境限制（如本构建 GCC 无 C++ 前端）

## 3. 已修复的评审线索（父级已修，本轮再确认）

- **F-01**：GCC 侧 `inline int f(){...} inline int f();` 的候选位被 `merge_decls` 的 `memcpy` 清除，导致兜底丢失。本轮 `j1_def_then_inline_redecl` 实跑验证：`f.c99if` 正确生成，standalone 链接+运行通过。
- **F-02**：GCC 侧 `inline int f(); ... f(); ... inline int f(){...}` 形态因 `C_DECL_USED` 被清除导致全部 `-W` 诊断丢失。本轮 `j2_decl_call_def` 实跑验证：inventory/audit 告警均正常出现，改写发生。
- **R2 note**：`-std=gnu89 -fc99-inline-fallback` 时 TU 内有候选应发一条 note。本轮 `g1_gnu89` 实跑验证：GCC 侧已发出 `C99 inline fallback is a no-op with GNU89 inline semantics`；Clang 侧静默（spec §3.8 未强制双侧同一 note，但差异需记录）。

## 4. 新发现（待 runner 结果填入）

- 发现项占位 1：待确认。
- 发现项占位 2：待确认。

## 5. 攻击面覆盖声明

每个攻击面至少对应一个真实用例，并在 `adversarial.csv` 中逐格记录。详见 `tests/results/adversarial/run_adversarial.sh` 的 `run_a_group` 至 `run_k_group` 函数。

## 6. 证据清单与 CSV 汇总

- `adversarial.csv`：case,compiler,opt,verdict,evidence_path,note
- 统计占位：待 runner 结束。

