# Phase 2 dev_memory（诊断三件套）

## 1. 目标与产出

按 design.md §7 Phase 2（PR-2）实现诊断三件套并全绿回归：
- `-Wc99-inline-static`：双侧对 C99 inline 候选函数引用的 mutable static / thread_local 对象发警告；`-Werror=c99-inline-static` 可升级为 error；C++ 下静默 no-op。
- VM-sizeof 台账：VLA size 表达式中的函数引用（即使被逗号表达式丢弃、不产生 IR use）在 GCC 台账中记录为 `address-taken`，Clang 侧同步。
- `-fc99-inline-fallback` × PCH：双侧响亮报错。

## 2. 关键决策与弯路

### 决策 D2-1：`-Wc99-inline-static` 挂接点选在 `check_inline_statics` 前置
GCC 原有 `check_inline_statics` 在 TU 末遍历 `c_inline_statics` 链表，对 `csi_internal` / `csi_modifiable` 分别 pedwarn。最初把新警告只放在 `csi_modifiable` 分支内，导致测试用例（file-scope `static int s; inline int f(void) { return s++; }`）不触发——该形态在 GCC 前端被记为 `csi_internal`，不是 `csi_modifiable`。**修复**：把警告上移到 `switch` 之前，对两种 `csi` 类型统一生效，同时用 `TREE_READONLY` 过滤 const static（`static const int c` 不应触发）。

### 决策 D2-2：TLS 与 static 分开发消息
测试断言按 `references static object` / `references thread_local object` 分别 grep。Clang 侧原生就分两条消息；GCC 侧最初统一写 `mutable static object`，导致 `tls_inline.c` 断言失败。**修复**：在 `check_inline_statics` 中用 `DECL_THREAD_LOCAL_P(csi->static_decl)` 二分消息文本。

### 决策 D2-3：Clang VM-sizeof 台账走 AST 层补漏
GCC 的引用台账在 `c-typeck.cc` 中暂存、`pop_maybe_used` 按 `c_type_variably_modified_p` 提交，天然覆盖 VLA size。Clang 的 R9 判据是 IR use 分析（`hasC99InlineFallbackRuntimeNonCallUse`），但 `int a[(f, n)]` 中 `f` 作为逗号左操作数被求值后丢弃，**不产生任何 IR use**，IR 台账漏记。**修复**：新增 `C99InlineFallbackVLASizeReferenceFinder`（AST 层），在 `finalizeC99InlineFallbacks` 中当 IR 判据为 false 时回退到 AST 扫描 VLA size 表达式。

弯路：第一版 finder 覆写 `TraverseVariableArrayType` 想手动控制 `InVLASize` 标志，但 `RecursiveASTVisitor` 对带 `TypeSourceInfo` 的 VarDecl 走 `TraverseTypeLoc` 而非 `TraverseType`，导致覆写不生效、finder 永远找不到引用。**教训**：Clang AST 遍历对 Type 与 TypeLoc 是两套入口，必须同时覆写 `VisitVariableArrayType` 和 `VisitVariableArrayTypeLoc`。

### 决策 D2-4：PCH 报错双侧都放编译期入口
- Clang：Sema.cpp 在 `LangOpts.C99InlineFallback && LangOpts.CompilingPCH` 时发 `err_c99_inline_fallback_pch`。
- GCC：`pop_file_scope` 在 `pch_file && flag_c99_inline_fallback` 时 `fatal_error`。
两侧都要求非零退出码，runner 已断言。

## 3. 验证记录

- `bash tests/runners/run_phase2_additions.sh`：14/14 pass（GCC 7 + Clang 7）。
- `bash tests/runners/run_phase1_additions.sh`：12/12 pass（无回归）。
- `bash tests/runners/run_r7_r5_resident_regressions.sh`：10 套件 pass（含 known baseline gcc14 weak_inline 13/14）。

原始日志：`tests/results/phase2-additions/`、`tests/results/phase1-additions/`、`tests/results/r*-*/`。

## 4. Review 启动策略（Phase 2，决策 D2-5）

沿用 Phase 1 的 4 并行 subagent 策略，但 prompt 聚焦 Phase 2 新增面：
1. **代码质量审计**：重点审 `check_inline_statics` 警告位置、GCC `c99_inline_fallback_candidate_p` 调用时机、Clang AST finder 的遍历正确性与内存安全。
2. **spec 符合度**：对照 spec §3.2 R6/R7b、§3.6 诊断、§3.7 GCC 机制，逐条核对双侧实现。
3. **对抗性攻击**：构造静态/线程局部/const/地址已取/非候选等边界用例，实跑双侧编译器试图打破断言。
4. **证据真实性抽查**：核验 `tests/results/phase2-additions/assertions.csv` 每行与原始日志的一致性。

原始 prompt 与反馈存 `docs/review/phase_2_review_result.md`。
