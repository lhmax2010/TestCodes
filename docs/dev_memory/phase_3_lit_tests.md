# Phase 3 dev_memory（lit/DejaGnu 测试套件）

## 1. 目标与产出

按 design.md §7 Phase 3（PR-3）将 spec §5 常驻回归资产落地为 lit（Clang）与 DejaGnu 风格（GCC）测试套件。

产出：
- Clang lit 测试 14 个：`llvm/clang/test/CodeGen/c99-inline-fallback/`，全部通过。
- GCC DejaGnu 测试文件 5 个：`gcc/gcc/testsuite/gcc.dg/c99-inline-fallback/`。
- GCC DejaGnu 风格 runner：`tests/runners/run_gcc_dejagnu_c99_inline_fallback.sh`（5/5 pass）。

## 2. 关键决策

### 决策 D3-1：lit 测试用 `-cc1` 直驱而非 driver
所有 lit 测试用 `%clang_cc1`（即 `clang -cc1`）直接驱动前端，避免 driver 层干扰。预期失败的测试（PCH、-Werror）用 `not %clang_cc1 ... | FileCheck` 处理 lit 的 pipefail 语义。

### 决策 D3-2：GCC DejaGnu 测试文件 + shell runner 双轨
本环境无 DejaGnu `runtest`（`which runtest` 为空），无法直接跑 `.exp` 框架。裁定：测试文件按 DejaGnu 格式编写（`dg-do`/`dg-options`/`dg-warning`/`dg-error`/`dg-final`），同时提供 `run_gcc_dejagnu_c99_inline_fallback.sh` 做等价覆盖。该 runner 直接编译并断言诊断/符号输出，与 DejaGnu 语义一致。

### 决策 D3-3：lit 覆盖矩阵对齐 §5 最小集
14 个 lit 测试覆盖：
- 基本改写（basic-fallback）
- 排除原因规范序（exclusion-reasons）
- `-Wc99-inline-static` 正/负/TLS（warn-c99-inline-static）
- `-Werror=` 升级（werror-c99-inline-static）
- VM-sizeof 台账（vm-sizeof-ledger）
- 未求值语境（unevaluated-contexts）
- PCH 响亮报错（pch-error）
- C++ 静默 no-op（cpp-noop）
- 地址同一性 P0（address-identity）
- VLA typeof（vla-typeof）
- LTO 冒烟（lto-smoke）
- C23 模式（c23-mode）
- O2 + -fno-inline（o2-fno-inline）
- _FORTIFY_SOURCE 集成（fortify-source）

## 3. 验证记录

- `build/llvm-r6/bin/llvm-lit -v llvm/clang/test/CodeGen/c99-inline-fallback/`：14/14 pass。
- `bash tests/runners/run_gcc_dejagnu_c99_inline_fallback.sh`：5/5 pass。
- `bash tests/runners/run_phase2_additions.sh`：14/14 pass（无回归）。
- `bash tests/runners/run_phase1_additions.sh`：12/12 pass（无回归）。
- `bash tests/runners/run_r7_r5_resident_regressions.sh`：10 套件 pass（无回归）。

## 4. Review 启动策略（Phase 3，决策 D3-4）

沿用 4 并行 subagent：
1. **代码质量审计**：lit 测试的 FileCheck 模式健壮性、GCC runner 的断言完备性。
2. **spec 符合度**：§5 常驻矩阵逐项映射到 lit/DejaGnu 测试格。
3. **对抗性攻击**：试图让 lit 测试误过/误挂。
4. **证据真实性抽查**：核验 lit 输出与 runner 日志的一致性。

原始 prompt 与反馈存 `docs/review/phase_3_review_result.md`。
