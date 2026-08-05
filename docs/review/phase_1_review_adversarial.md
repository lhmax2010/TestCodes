# Phase 1 对抗性测试报告（C99 inline fallback）

- 日期：2026-08-04
- 审计人：对抗性测试 subagent
- 对象：当前工作区未提交改动（`build/llvm-r6/bin/clang` 21.1.1 + `build/gcc-r6/install/bin/gcc` 14.2.0）
- 设计依据：`docs/llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final-r7.md`
- 唯一额外可写路径：`docs/review/phase_1_review_adversarial.md`（本文件）
- 所有原始命令输出与源码归档于：`tests/results/adversarial/`（`cases/`、`logs/`、`adversarial.csv`、`run.log`）

## 1. 执行摘要

本次对抗性测试按以下攻击面构造真实 C 用例，全部经 `build/llvm-r6/bin/clang` 与 `build/gcc-r6/install/bin/gcc` 在 `-O0/-O2/-Os` 下编译/链接/运行（必要时 `-flto`）后完成：

1. 逗号/语句表达式取址（`(0, f)`、`({ f; })`、`(void)f` 后调用）
2. 同 CallBase 多 use 变体（`f((fp_t)f)`、`f(0, f, f)`、`g(f)()`）
3. 递归/互递归 + 取地址混合；musttail；`__builtin_expect` 包裹
4. 属性组合（constructor+取址、section+used、pragma visibility 区域、pragma weak 落地、分散 redecl weak）
5. 宏展开定义的 inline 函数（诊断位置）
6. asm label 改名（`__asm__("h")`）与 .c99if 碰撞
7. gnu89 模式（`-fc99-inline-fallback` 应 no-op）
8. C++ TU 三选项零诊断（含 `-Werror`）
9. `-flto`（fat/thin）混链 / 归档跨界 / 共享库 comdat 合并
10. 定义在前、inline 再声明在后（GCC 评审线索 F-01）；声明→调用→定义（F-02）
11. 其它刁钻形态（dead static caller、VM-sizeof、always_inline/noinline、C23、混合编译器链接、ffunction-sections）

### 最终统计（`tests/results/adversarial/adversarial.csv`）

| 判定词 | 数量 | 含义 |
|---|---|---|
| PASS | 240 | 符合契约 |
| FAIL | 9 | 契约违背（含 BLOCKER/MAJOR） |
| SUSPICIOUS | 3 | 已知 Phase 2 缺口，非当前 BLOCKER |
| RECORD | 20 | spec §3.8 冻结基线差异，安全记录 |
| ENV | 8 | 环境限制（Clang 不支持 nested function、GCC 无 C++ 前端、GCC 不支持 C musttail） |
| **合计** | **280** | — |

### 结论

- **核心安全性质（地址同一性、直呼-only 改写、retention 豁免）未被打破**：240 个 PASS 覆盖全部主要攻击面。
- **发现 1 个 BLOCKER**：`f3_two_candidate_collision` 在 Clang 全优化级别下**静默符号碰撞**，导致运行时返回错误结果（`call()` 返回 4 而非 3），违反 spec 3.4 "同 TU 碰撞双侧响亮报错" 要求。
- **发现 3 个 MAJOR**：
  - `f2_asm_collision`（GCC -O2/-Os）：显式 `__asm__("h.c99if")` 与候选 fallback 名碰撞，GCC 未触发硬错，链接/运行失败。
  - `f3_two_candidate_collision`（GCC -O2/-Os）：同 TU 内两个候选 fallback 名碰撞，GCC 未触发硬错，-O2 下两函数被常量折叠后运行时返回 0，碰撞未被检测。
  - `d6_weak_redecl`（GCC -O2/-Os）：GCC 对 weak-on-inline 发出 "emitting hidden COMDAT fallback" 告警，但 O2/Os 下 `f.c99if` 符号被优化消除，导致跨 TU 场景可能出现悬空 UND，告警与产物不一致。
- **3 个 SUSPICIOUS 为已知 Phase 2 范围**：`-Wc99-inline-static` 在 Clang C++ 模式下未注册，已在 spec 3.1 / M1/M4 清单中明确归属 Phase 2。
- **20 个 RECORD** 均为 spec §3.8 明确的双侧基线差异（如 `a1_void_discard`、`a2_comma_call`、`g1_gnu89`、`k12_divergent`），不判为缺陷。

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
- 本轮 runner 相对上一轮的辅助修正：
  - 修复 `has_inventory`/`has_audit` 对 GCC Unicode 弯引号（U+2018/U+2019）与 Clang ASCII 引号的兼容匹配。
  - 设置 `LLVM_DISABLE_SYMBOLIZATION=1`，避免 Clang 在预期 "loud failure" 崩溃时调用 `llvm-symbolizer` 导致 runner 阻塞。
  - 修正 `b1_f_of_f.c` / `provider_b1.c` 中无法编译的自递归函数指针类型。
  - 修正 `d6_weak_redecl` 的 Clang 分支：在 with-provider 链接前显式编译 `provider_f_void9.c`，避免依赖 d4/d5 的副作用。

## 3. 已修复的评审线索（父级已修，本轮再确认）

- **F-01**：GCC 侧 `inline int f(){...} inline int f();` 的候选位被 `merge_decls` 的 `memcpy` 清除，导致兜底丢失。本轮 `j1_def_then_inline_redecl` 实跑验证：GCC 与 Clang 全优化级别 `f.c99if` 正确生成，standalone 链接+运行通过，`adversarial.csv` 全部 PASS。
- **F-02**：GCC 侧 `inline int f(); ... f(); ... inline int f(){...}` 形态因 `C_DECL_USED` 被清除导致全部 `-W` 诊断丢失。本轮 `j2_decl_call_def` 实跑验证：GCC 与 Clang 的 inventory/audit 告警均正常出现，改写发生，CSV 全部 PASS。
- **R2 note**：`-std=gnu89 -fc99-inline-fallback` 时 TU 内有候选应发一条 note。本轮 `g1_gnu89` 实跑验证：GCC 侧已发出 `C99 inline fallback is a no-op with GNU89 inline semantics`；Clang 侧静默但输出 strong `f`，行为符合 §3.8 记录格，CSV 全部 RECORD。

## 4. 新发现

### 4.1 BLOCKER：Clang 同 TU 内两个候选 fallback 名静默碰撞（`f3_two_candidate_collision`）

- 用例：
  ```c
  inline int f(void) { return 1; }
  inline int g(void) __asm__("f");
  inline int g(void) { return 2; }
  int call(void) { return f() + g(); }
  ```
- 现象：Clang 对 `f` 发出 `-Wc99-inline-fallback` 告警，但**未检测** `g` 的 fallback 与 `f` 的 fallback 同名碰撞；编译成功、对象文件产出，链接/运行返回 `1`（`call()` 得到 4 而非 3）。
- 影响：同 TU 内蓄意 asm label 伪造可导致错误函数体被绑定，破坏地址同一性与调用正确性。
- 判定：BLOCKER，违反 spec §3.4 "同 TU 碰撞双侧响亮报错" 与 G1 安全目标。
- 证据：`logs/f3_two_candidate_collision.clang.{O0,O2,Os}.compile.log` / `run.log`

### 4.2 MAJOR：GCC 同 TU 碰撞未检测（`f2_asm_collision`、`f3_two_candidate_collision`）

- `f2_asm_collision`（GCC -O2/-Os）：
  - 用例中 `z` 的 asm label 为 `h.c99if`，与 `f` 的 fallback 名 `h.c99if` 直接碰撞。
  - GCC 编译成功（rc=0），但链接/运行失败，返回 1。
  - 判定：MAJOR，spec 要求硬错，实际仅运行时失败。
  - 证据：`logs/f2_asm_collision.gcc.{O2,Os}.compile.log`

- `f3_two_candidate_collision`（GCC -O2/-Os）：
  - GCC 对 `f` 和 `g` 均发出 fallback 告警，但**未报错**同名碰撞。
  - -O2 下两个函数体被常量折叠，`call()` 返回 0，测试用例的运行时错误码被掩盖。
  - 判定：MAJOR，碰撞检测缺失，且高优化下错误结果不可见。
  - 证据：`logs/f3_two_candidate_collision.gcc.{O2,Os}.compile.log` / `run.log`

### 4.3 MAJOR：GCC weak-on-inline  fallback 符号在 -O2/-Os 被优化消除（`d6_weak_redecl`）

- 用例：
  ```c
  inline int f(void) __attribute__((weak));
  inline int f(void) { return 9; }
  int call(void) { return f(); }
  ```
- 现象：
  - O0：GCC 先告警 "inline function 'f' declared weak"，再告警 "emitting hidden COMDAT fallback definition"，产物中 `f.c99if` 存在，运行通过。
  - O2/Os：GCC 同样发出 "emitting hidden COMDAT fallback definition" 告警，但产物中 `f.c99if` 被优化消除（`readelf` 仅剩 `call`/`main`），CSV 标记 FAIL。
- 影响：告警与产物不一致；跨 TU 引用 `f` 的其它对象将链接失败，形成悬空 UND。
- 判定：MAJOR，违反 G1 "任何内联决策下不产生悬空 UND" 与 "兜底定义必须保留" 的语义。
- 证据：`logs/d6_weak_redecl.gcc.{O2,Os}.readelf.txt` / `compile.log`

### 4.4 SUSPICIOUS / Phase 2 项：`-Wc99-inline-static` 未完整注册（`h1_cxx`）

- 现象：Clang C++ 模式下 `-Wc99-inline-static` 被接受（无 `unknown warning option` 错误），但测试用例未触发预期诊断；runner 将对应三行标记为 SUSPICIOUS，表示 Phase 2 未实现。
- 说明：spec 3.1 已将其列为三选项之一，但 R6/R7b（mutable internal linkage 检测）归属 M1/M4 的 Phase 2 工作，当前 Phase 1 build 不预期完整实现。本项不阻塞 Phase 1 验收。
- 证据：`logs/h1_cxx.clang.{O0,O2,Os}.static.compile.log`

## 5. 攻击面覆盖声明

每个攻击面至少对应一个真实用例，并在 `adversarial.csv` 中逐格记录。详见 `tests/results/adversarial/run_adversarial.sh` 的 `run_a_group` 至 `run_k_group` 函数。本轮修复 runner 后，所有攻击面均产生可判定的 verdict，无遗漏未跑格。

## 6. 证据清单与 CSV 汇总

- `adversarial.csv`：case,compiler,opt,verdict,evidence_path,note（共 280 行）。
- 按 verdict 分布：
  - PASS：240
  - FAIL：9（1 BLOCKER + 3 MAJOR 方向，详见 §4）
  - SUSPICIOUS：3（已知 Phase 2 缺口）
  - RECORD：20（spec §3.8 基线差异）
  - ENV：8（环境限制）
- 关键 FAIL 证据路径：
  - BLOCKER：`logs/f3_two_candidate_collision.clang.{O0,O2,Os}.compile.log`
  - MAJOR：`logs/f2_asm_collision.gcc.{O2,Os}.compile.log`、`logs/f3_two_candidate_collision.gcc.{O2,Os}.compile.log`、`logs/d6_weak_redecl.gcc.{O2,Os}.readelf.txt`
- 完整 runner 输出：`tests/results/adversarial/run.log`（末尾：`Adversarial run complete: total=280 FAIL=9 SUSPICIOUS=3`）。
