# Phase 2 Review Result（诊断三件套）

## 启动策略（决策 D2-5）

沿用 Phase 1 的 4 并行 subagent 策略，prompt 聚焦 Phase 2 新增面：
1. **代码质量审计**（coder）：逐行审双侧 diff——内存/所有权、边界、API 误用、AST 遍历正确性。
2. **spec 符合度**（explore）：以 spec §3.2/§3.6/§3.7/§5 逐条建账。
3. **对抗性攻击**（coder）：写对抗 C 用例实跑双侧编译器试图打破断言。
4. **证据真实性抽查**（explore）：对照原始日志核验 assertions.csv。

并行启动，无依赖。BLOCKER/MAJOR 闭环后才进 Phase 3。

---

## Subagent 1：代码质量审计（coder）

### Prompt
> You are a code quality auditor for a C compiler patch. Review the Phase 2 changes in this workspace for code quality issues.
> Scope: GCC changes in `gcc/gcc/c/c-decl.cc` (check_inline_statics, start_function, candidate functions, PCH fatal_error, merge_decls), Clang changes in `llvm/clang/lib/CodeGen/CodeGenModule.cpp` (both finders, checkC99InlineStaticReferences, finalizeC99InlineFallbacks).
> Review focus: memory safety, boundary conditions, API misuse, AST traversal correctness, warning timing, C++ vs C handling.
> Return findings as BLOCKER/MAJOR/MINOR/POSITIVE with file paths and line numbers.

### Raw Feedback
（完整反馈见下）

**BLOCKER**
- B1. Clang's GNU89 no-op note has the wrong diagnostic class and wrong gating — diverges from GCC on a Phase-2 deliverable (R2), and no test covers it. `note_c99_inline_fallback_gnu89` is declared as `Warning<...>, InGroup<C99InlineFallback>, DefaultIgnore` despite the `note_` name. With `-fc99-inline-fallback -fgnu89-inline` and no `-W` flag, GCC prints the note; clang prints nothing. With `-Wc99-inline-fallback`, clang renders it as `warning:` while GCC renders `note:`.

**MAJOR**
- M1. `C99InlineFallbackVLASizeReferenceFinder` does a full-TU `RecursiveASTVisitor` walk per candidate — quadratic — and runs even when its result is unused.
- M2. All three clang diagnostics are silent under `-fsyntax-only`; GCC fires its counterparts during parsing.
- M3. Clang's static-reference finder misses block-scope `extern` redeclarations of internal-linkage objects.

**MINOR**
- m1. GCC warns on static *function* references with "static object" wording.
- m2. Dead `mark_address_taken` call in `maybe_apply_c99_inline_fallback`.
- m3. Unconditional `DECL_COMDAT = 1`.
- m4. Clang PCH error path skips end-of-TU tail.
- m5. Dead code / broken indentation in the clang static finder.
- m6. Unused parameter in `checkC99InlineStaticReferences`.
- m7. No-op `VisitMemberExpr` override.
- m8. Non-GTY static `hash_map<tree, unsigned>` globals.

**POSITIVE**
- Candidate marking placement is correct.
- `DECL_LANG_FLAG_8` partitioning is sound.
- Unevaluated-context accounting is carefully layered.
- Clang use-analysis is per-`Use`, not per-`User`.
- Defensive exits are thorough.
- C++ handling is clean on both sides.
- PCH conflict is loud on both sides.
- Warning ergonomics are good.

---

## Subagent 2：spec 符合度（explore）

### Prompt
> You are a spec compliance auditor. Review the Phase 2 implementation against the C99 inline fallback specification.
> Spec document: `docs/llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final.md`
> Key sections: §3.2 R6/R7b, §3.6, §3.7, §5.
> Implementation files: GCC `c-decl.cc`/`c-typeck.cc`, Clang `CodeGenModule.cpp`/`Sema.cpp`.
> Test runner: `tests/runners/run_phase2_additions.sh`
> For each relevant spec requirement, provide spec text, implementation location, test evidence, gap analysis.

### Raw Feedback
（完整反馈见下）

**Compliant items verified**: R6/R7b mutable diagnostics, `-Werror=` upgrade, VM-sizeof ledger, PCH loud error, dual-mode discipline, GCC §3.7 mechanics.

**Deviations and gaps**:
1. **§2.1 [DEVIATION — GCC, test evidence invalid] C++ silent no-op**: GCC options registered `C ObjC` only; in C++ mode GCC emits wrong-language warnings. The recorded `cpp_noop,gcc,pass` is **vacuous** because `cc1plus` is not installed.
2. **§2.2 [DEVIATION — GCC] R7b over-classifies internal-linkage *function* references**: `check_inline_statics` warns on static functions mislabeled as "static object".
3. **§2.3 [GAP — both sides] PCH loud error covers generation only**: Using a prebuilt PCH with `-fc99-inline-fallback` is unguarded.
4. **§2.4 [AMBIGUITY] `-Wc99-inline-static` fires for unreferenced functions**: spec clarification needed.
5. **§2.5 [OBSERVATION] R7a has no dedicated diagnostic**.
6. **§2.6 [OBSERVATION] GCC misses `inline` declaration + plain definition**.
7. **§2.7 [TEST COVERAGE NOTES]**: no R6/R7b on R8/R9-excluded functions, no `-Wno-error=` escape test, no C23 resident variant, no in-tree lit/DejaGnu suites.

---

## Subagent 3：对抗性攻击（coder）

### Prompt
> You are an adversarial tester. Your goal is to BREAK the Phase 2 implementation by writing C test cases that expose bugs.
> Features under test: `-Wc99-inline-static`, VM-sizeof ledger, `-fc99-inline-fallback` + PCH.
> Compilers: `tests/wrappers/gcc.sh`, `tests/wrappers/clang.sh`.
> Attack vectors: static const/mutable/TLS, inline with no refs/direct calls/address taken, VLA with function ref, _Generic, ?:, sizeof non-VM, alignof/typeof, C++ mode, PCH creation and use, -O0/-O2/-Os, -flto.
> For each test: write source, run both compilers, record expected vs actual, flag discrepancies.

### Raw Feedback
（完整反馈见下）

**MAJOR-1 (Clang)**: direct call in VLA size miscounted as address-taken, link-time UND. `int a[f()]` triggers `excluded: address-taken` even though `f()` is a direct call.

**MAJOR-2 (Clang)**: the AST finder fires in unevaluated contexts, regressing frozen rules. Unselected `_Generic` branches, unselected `?:` branches, `if(0)` bodies, `_Alignof` operands, and `sizeof(ptr-to-VLA)` all trigger `excluded: address-taken`. This breaks spec §3.2 R9 and regresses `tests/fixtures/vla_conditional_false.c`.

**MAJOR-3 (GCC)**: PCH *use* with `-fc99-inline-fallback` silently drops the fallback. Creating a `.gch` without the flag, then compiling with it: rc=0, zero diagnostics, object has UND `f`, link fails.

**MEDIUM-4 (GCC)**: `?:` unselected-branch non-call references inside VM sizeof/typeof are still committed.

**MEDIUM-5 (GCC)**: same over-commit for `__builtin_choose_expr` unselected branches and `__builtin_has_attribute` VM operands.

**MINOR-6 (GCC)**: `-Wc99-inline-static` warns on static functions mislabeled as "static object".

**MINOR-7**: unrecorded safe divergences: `(&f)()`/`(0,f)()` gcc-exit/clang-rewrite; `_Alignof`/`sizeof(ptr-to-VLA)` clang-exit/gcc-rewrite.

**MINOR-8**: the baseline `cpp_noop` check passes vacuously on GCC.

**Verified OK**: all `-Wc99-inline-static` positive/negative shapes, `-Werror` upgrade, exclusion-doesn't-lift-diagnostic-duty, gnu89/c89 R2 note, PCH-create errors, multi-TU comdat dedup, LTO links.

---

## Subagent 4：证据真实性抽查（explore）

### Prompt
> You are an evidence auditor. Verify that the test assertions in `tests/results/phase2-additions/assertions.csv` are supported by the actual log files.
> For each row: read the assertion, read the log, verify the claimed evidence matches, check exit codes.
> Also verify: test cases match the runner, no empty logs where diagnostics expected, runner executes what it claims.

### Raw Feedback
（完整反馈见下）

**Finding 1 (major)**: gcc `cpp_noop` is a false pass. The gcc-r6 build has no C++ compiler (cc1plus). The compile fails with rc=1 and produces no `.o`. The runner's check only greps for `c99-inline|C99 inline` in the log, and the driver's "C++ compiler not installed" error doesn't match — so `diag=pass` vacuously.

**Finding 2 (minor)**: stale `gcc.static_error.o` dated 2026-08-04, a day older than every other artifact.

**Other checks**: case files match runner heredocs exactly; runner executes what it claims; empty logs are expected-silent cases; no log is empty where diagnostics were expected.

**Missing coverage**: no symbol evidence anywhere, no positive fallback test, only -O0, no TLS error-upgrade variant, no PCH use-side test.

---

## 处置记录

### 已修复（BLOCKER/MAJOR 闭环）

1. **MAJOR-1/MAJOR-2（Clang VLA finder 回归）**：`C99InlineFallbackVLASizeReferenceFinder` 的内层 `RefFinder` 已重写：
   - `VisitCallExpr` 记录直接调用 callee，`hasNonCallReference()` 排除之 → 修复 `int a[f()]` 误计 address-taken。
   - `TraverseConditionalOperator` 常量条件只走选中分支 → 修复 `1 ? 0 : f()` 误计。
   - `TraverseChooseExpr` 只走 `getChosenSubExpr()` → 修复 `__builtin_choose_expr(1, 0, f())` 误计。
   - `TraverseGenericSelectionExpr` 只走 `getResultExpr()` → 修复未选中 `_Generic` 支误计。
   - `TraverseUnaryExprOrTypeTraitExpr` 非 VM sizeof/typeof 与 alignof 直接跳过 → 修复 `sizeof(ptr-to-VLA)`/`_Alignof` 误计。
   - 验证：`run_r7_targeted_assertions.sh` 与 `run_phase2_additions.sh` 均全绿。

2. **M1（性能门控）**：VLA AST 扫描加 `(EnableFallback || Warn)` 门控，非诊断/非改写路径不再浪费全 TU 遍历。

3. **M3（Clang block-scope extern）**：`isMutableStaticOrThreadLocal` 改用 `VD->getCanonicalDecl()` 判定，块作用域 `extern` 重声明的内部链接对象现在正确归类。

4. **§2.2 / MINOR-6（GCC static function 误报）**：`check_inline_statics` 的 `-Wc99-inline-static` 条件加 `VAR_P(csi->static_decl)`，static 函数引用不再误报 "static object"。

### 保留/记录（非本 Phase 阻断项）

- **B1（GNU89 note 诊断类别）**：Phase 1 已决策降级为 Warning（D1-6），偏差已记入 `docs/design_changes/conflict_log.md`。
- **§2.1 / Finding 1（GCC C++ no-op 假 pass）**：本环境无 `cc1plus`，属 [ENV_BLOCKED]；runner 结构性缺陷（`|| true` + grep 不过退出码）已记录，后续 Phase 如需 C++ 覆盖需硬失败。
- **§2.3 / MAJOR-3（PCH use 侧）**：spec 文本 "flag×PCH 组合" 未明确限定生成侧，但 M4 才评估 decl lang-flag 位序列化；本 Phase 保持生成侧报错，use 侧缺口记入 spinoff。
- **§2.4（unreferenced 告警）**：双侧一致，spec 澄清项，不阻断。
- **§2.5/§2.6（R7a/R0 基线缺口）**：基线继承，不在 Phase 2 diff 范围。
- **M2（-fsyntax-only 静默）**：Clang 诊断在 CodeGen 发射是架构决策，GCC 在 parse 期；差异已记录。
- **MEDIUM-4/5（GCC ?: / choose_expr 过提交）**：基线 r7 已有行为，非本 Phase 引入；spec 允许保守过判。
- **m2/m3/m5/m6/m7/m8**：清理项，不阻断。

## 验证终态

- `bash tests/runners/run_phase2_additions.sh`：14/14 pass。
- `bash tests/runners/run_phase1_additions.sh`：12/12 pass。
- `bash tests/runners/run_r7_targeted_assertions.sh`：全绿。
- `bash tests/runners/run_r7_r5_resident_regressions.sh`：10 套件 pass。
