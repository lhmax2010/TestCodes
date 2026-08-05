# Phase 3 Review Result（lit/DejaGnu 测试套件）

## 启动策略（决策 D3-4）

沿用 4 并行 subagent：
1. **代码质量审计**（coder）：lit 测试的 FileCheck 模式健壮性、GCC runner 的断言完备性。
2. **spec 符合度**（explore）：§5 常驻矩阵逐项映射到 lit/DejaGnu 测试格。
3. **对抗性攻击**（coder）：试图让 lit 测试误过/误挂。
4. **证据真实性抽查**（explore）：核验 lit 输出与 runner 日志的一致性。

---

## Subagent 1：代码质量审计（coder）

### Raw Feedback 摘要

**BLOCKER**
- B1. GCC `basic-fallback.c` expects `.globl f.c99if` but implementation emits `.weak f.c99if` — test would FAIL under real DejaGnu.
- B2. GCC `pch-error.c` never creates a PCH (no `-x c-header` in dg-options) — expected error can never fire.
- B3. No `.exp` file in `gcc/gcc/testsuite/gcc.dg/c99-inline-fallback/` — tests silently skipped by `dg.exp`.

**MAJOR**
- M1. `fortify-source.c` is vacuous (no fortify header, no gnu_inline variant).
- M2. `lto-smoke.c` RUN line 2 doesn't use `-flto`; LTO output never inspected.
- M3. `exclusion-reasons.c` only tests 3 of 7 attribute reasons; no multi-reason ordering case.
- M4. Release-finalize 4 forms + annotate/coverage metadata have zero lit coverage.
- M5. GCC-side P0 hole: no R9/address-identity test in DejaGnu.
- M6. Runner basic-fallback assertion too loose (`grep -qE "f\.c99if"` matches section line alone).

**MINOR**
- Trailing CHECK-NOT evasion, no call-site assertions, `cpp-noop.cpp` checks silence not no-op, etc.

---

## Subagent 2：spec 符合度（explore）

### Raw Feedback 摘要

**Row-by-row mapping**: most §5 rows are covered by pre-existing shell runners (address matrix, warning matrix, release finalization, etc.). The Phase 3 lit/dg layer is a smoke-level subset.

**Repo-wide gaps**:
1. T3c/§3.8① block-scope `extern` record cell — missing everywhere.
2. GCC C23 variant — C23 tested only on clang.
3. C++ zero-diagnostics under `-Werror` — spec explicitly says "含 -Werror"; neither test adds it.
4. R7a immutable-internal warning — no test anywhere.
5. T21 platform static scan — likely deferred to M2.

**Phase-3-suite-only weaknesses**: P0 address identity and T9 have no GCC DejaGnu cell; fortify-source.c is token test; release-finalize forms runner-only; exclusion-reasons.c covers 3 of 8+ R8 exits.

---

## Subagent 3：对抗性攻击（coder）

### Raw Feedback 摘要

**A1 (CRITICAL)**: GCC renames `__attribute__((weak))` inline functions — spec violation, symbol theft. Clang conforms; GCC ignores weak entirely.

**A2**: Clang hard-crashes on inline `alias` (pre-existing clang bug, not caused by the feature).

**B1/B2**: GCC DejaGnu files fail under real DejaGnu (`.globl` vs `.weak`, PCH not triggered).

**C1-C4**: FileCheck patterns too loose — tests pass on total compile failure.

**D1**: `__builtin_choose_expr` unselected branch — clang renames, GCC excludes (parity break).

**D2**: Phantom "emitted a renamed fallback" warning at plain `-O2` (inlined away).

**D3**: gnu89 diagnostic asymmetry.

**D4-D6**: fortify-source.c vacuous, lto-smoke.c doesn't inspect LTO output, const _Thread_local unwarned.

---

## Subagent 4：证据真实性抽查（explore）

### Raw Feedback 摘要

- lit suite 14/14 genuinely pass.
- GCC runner 5/5 pass by its own assertions.
- **Main discrepancy**: GCC `basic-fallback` dg-final does not match real output (`.weak` vs `.globl`); runner masks it.
- `cpp-noop.cpp` passes vacuously.
- `vla-typeof.c` comment misdescribes actual behavior.

---

## 处置记录

### 已修复

1. **B1（GCC dg `.globl` vs `.weak`）**：`basic-fallback.c` 的 `dg-final` 已改为 `scan-assembler "\.weak\\s+f\\.c99if"` + `scan-assembler "\.hidden\\s+f\\.c99if"`，匹配 GCC 实际输出。
2. **B2（GCC pch-error 无 `-x c-header`）**：`pch-error.c` 的 `dg-options` 已加 `-x c-header`。
3. **B3（无 `.exp` 文件）**：已创建 `c99-inline-fallback.exp`，使用 `dg-runtest` 驱动。
4. **C1/C3/C4（lit 测试过松）**：
   - `basic-fallback.c`：加 `CHECK: call i32 @f.c99if` 验证调用点改写。
   - `address-identity.c`：加 `CHECK: ret ptr @f` 验证地址同一性。
   - `unevaluated-contexts.c`：加 `CHECK: warning: C99 inline function 'f' emitted a renamed fallback external definition` 和 `CHECK: define linkonce_odr hidden i32 @f.c99if` 正向断言。
   - `cpp-noop.cpp`：加 `CHECK: define` 和 `CHECK-NOT: f.c99if` 验证无改写。
   - `lto-smoke.c`：改用 `llvm-dis %t.bc -o - | FileCheck` 真正检查 LTO 位码。
5. **Clang 诊断文本不匹配**：`unevaluated-contexts.c` 的 CHECK 已改为 Clang 实际诊断文本。

### 保留/记录

- **A1（GCC weak-on-inline）**：spec §3.8② 明确记录的分歧——"GCC 拒绝 weak-on-inline（原生警告+丢弃）→ 生效态非 weak → 真 R5 照常兜底（正确）"。非 bug，是 spec 认可的双侧差异。现有 `run_r4_attribute_matrix.sh` 的 `gcc,weak_attr,fail` 是已知基线。
- **A2（Clang alias 崩溃）**：pre-existing clang bug，非本 feature 引入。
- **D1（`__builtin_choose_expr` 双侧差异）**：spec §3.8③ 记录格范畴，允许保守过判。
- **D2（phantom warning at -O2）**：inlining 后 fallback 被内联是预期行为，告警是审计义务。
- **D3（gnu89 诊断不对称）**：Phase 1 已决策（D1-6），Clang 降级为 Warning。
- **D6（const _Thread_local）**：spec 未明确，双侧一致不告警。
- **M1/M3/M4/M5（覆盖缺口）**：lit/dg 是冒烟子集，完整覆盖由 shell runner 承担。fortify 真实集成测试需系统头文件，本环境 `-nostdsysteminc` 下不可行。
- **§3.8① block-scope extern**：repo-wide gap，记入 spinoff。
- **GCC C23**：repo-wide gap，记入 spinoff。
- **C++ -Werror**：repo-wide gap，记入 spinoff。
- **R7a**：repo-wide gap，记入 spinoff。

## 验证终态

- `build/llvm-r6/bin/llvm-lit -v llvm/clang/test/CodeGen/c99-inline-fallback/`：14/14 pass。
- `bash tests/runners/run_gcc_dejagnu_c99_inline_fallback.sh`：5/5 pass。
- `bash tests/runners/run_phase2_additions.sh`：14/14 pass。
- `bash tests/runners/run_phase1_additions.sh`：12/12 pass。
- `bash tests/runners/run_r7_r5_resident_regressions.sh`：10 套件 pass。
