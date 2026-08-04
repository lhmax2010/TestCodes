# dev_memory · Phase 1 codegen 核心（2026-07-27）

## 1. 范围裁定（决策 D1-1）

工单 PR-1 文本以 Clang 为主，但出口判据 = "R7 全套常驻回归重跑全过"，矩阵为双编译器（地址 44 / VLA 48 / 告警 76+2 / Release 12 等）。R6 GCC 携带 3 个已知缺陷（`_Generic` 去重 P0、缺 ≥1 直呼前置 P1、缺 R0 显式排除 P1）时不修复矩阵不可能全绿。**裁定：Phase 1 同时落地双侧 R7 级修复**；GCC `flag_hosted` 配对按 spec 明确归属 M4，不在本 Phase（已知边界 §3.8④，hosted 平台影响≈0，记入 FINAL_SUMMARY 薄弱点候选）。

## 2. 缺陷清单与修复方案（自 spec/证据链推导，未读 r6-to-r7 patch）

### Clang（llvm/clang/lib/CodeGen/CodeGenModule.cpp + DiagnosticSemaKinds.td）
- K1【P0】R9 User 粒度误读：`f(0, f)` 同一 CallBase 的参数位引用被算作直呼 → 误改写。修：`hasOnlyC99InlineFallbackDirectCalls` / `hasC99InlineFallbackRuntimeNonCallUse` 改逐 `Use` 遍历 + `CallBase::isCallee(&U)`；retention 链判定复用既有 `isC99InlineFallbackRetentionUse`（Visited 集合提升到调用方，跨 use 幂等）。
- K2【P1】R0 main 无显式排除。修：候选判定加 `Def->isMain()`（hosted 自含，spec §3.2 R0 落地方式）。
- K3【P2】同 TU `.c99if` 碰撞会逃逸成 `f.c99if.1`。修：改名前 `getModule().getNamedValue(FallbackName)` 非空 → 新诊断 `err_c99_inline_fallback_collision`（文案按冻结断言："cannot emit C99 inline fallback for %q0 because symbol %1 already exists"）→ 跳过改名；error 使编译失败且无 .o 产物。
- K4【P2】防御性退出（非 Function / 仅声明）原先静默 continue。修：Warn 开启时发 `warn_c99_inline_fallback_excluded`，原因串取 `" (excluded: definition-not-emitted)"`（**决策 D1-2**：冻结证据未固定该串——r7 断言表对该格只查符号不查诊断文本；自选自解释字面量，不与规范原因集 weak/visibility/.../address-taken 冲突）。

### GCC（gcc/c/{c-decl.cc,c-typeck.cc,c-parser.cc,c-tree.h,c-family/c.opt}）
- G1【P0】`_Generic` 选中支用 `walk_tree_without_duplicates` 去重遍历：`saved = f, f()` 中赋值 use 与直呼 use 共享 decl 节点被去重吞掉 → 漏判 address-taken → 误改写。修：改 `walk_tree` 按出现次数计数（模型自洽：references 含直呼位出现，direct_calls 单列，`references > direct_calls` 退出）。
- G2【P1】rewrite 无 ≥1 直呼前置：未引用候选也被改名（会被实际 emit 出 `.c99if`）。修：exclusion/诊断处理后、改写前要求"有记录引用 ∧ direct_calls ≥1"。
- G3【P1】main 双点排除：候选位创建（`start_function`）与终局分类（`c99_inline_fallback_candidate_p`）均加 `!MAIN_NAME_P (DECL_NAME (decl))`。
- G4 audit 时序：emitted 告警移到改写五步（改名→清 EXTERNAL→one_only→hidden→COMDAT）之后，对齐"audit 于改名提交时"。
- G5 引用计数 map 在 C TU 收尾释放并置空，含 PCH 早退路径（`c_parse_final_cleanups`）。
- G6 去 spike 化：删除 `-fspike-inline-fallback` 别名（c.opt）；`spike_c99_inline_fallback_candidate` 局部变量与 c-tree.h "Spike-only" 注释更名（P4 机械扫描"挂点旧措辞"类）。

## 3. 构建事故记录（走过的弯路）

- 弯路 1：GCC configure 缺 mpfr/mpc 头 → 复用 operation-package 的 gmp/mpfr/mpc/isl tarball 做 in-tree 依赖（决策 D1-3：不解包无关 RPM，不动系统包）。
- 弯路 2：git 树构建缺 flex/bison/m4（`gengtype-lex.cc` 缺失）→ 本地源码构建 m4-1.4.19/bison-3.8.2/flex-2.6.4 至 `build/tools/`。
- 弯路 3：首次 configure 在 flex 就位前运行，`FLEX=.../missing flex` 被烧进 Makefile 导致 SIGPIPE(Error 141)；config.status --recheck 不刷新该值 → **教训：删构建目录重新 configure 才是干净解**。
- 事故 4：clang 增量（-j16）+ gcc 全量（-j16）并发 → systemd-oomd 以内存压力杀掉 141 个进程（syslog 实证 13:56:24），两个后台构建丢失。整改：单链顺序构建、-n j8 上限、setsid nohup 脱离会话生命周期（脚本 `build/limited-build-chain.sh`）。

## 4. 测试策略（runner 移植，决策 D1-4）

冻结 runner 全部面向 armv7l-tizen + qemu-arm + GBS sysroot（/home/linhao 绝对路径），本环境不可直接执行。裁定：**语义保持式移植到 x86_64 宿主**（非 [ENV_BLOCKED]——可适配即适配）：
- 编译器 wrapper：clang=`build/llvm-r6/bin/clang`，gcc=`build/gcc-r6/install/bin/gcc`，lld=`build/llvm-r6/bin/ld.lld`，bfd=宿主 `ld`；
- 运行：qemu-arm → 原生执行；objdump/readelf 用宿主版；
- 重定位映射：R_ARM_CALL/JUMP24 → R_X86_64_PLT32；R_ARM_ABS32/GOT32/GOT_PREL → R_X86_64_32/32S/GOTPCREL（逐 runner 核对）；
- 用例源码原样复用 `verification/r7/artifacts/**/cases`、`pre-fix/cases`；断言逻辑逐格保留；
- 输出写 `tests/results/`（不污染冻结 verification/），原始日志全归档；移植映射表随 runner 头部注释固化。

## 5. Review 启动策略（Phase 1，决策 D1-5）

依据 spec 附录⑧（"四个实锤缺陷无任何单一评审者全覆盖"）与 P3 异构评审，Phase 1 起 **4 个并行 subagent**，分工按失效模式正交：

1. **代码质量审计**（coder 型，只读指令）：逐行审双侧 diff——内存/所有权、边界（空 uses、仅 retention 引用、递归）、LLVM/GCC API 误用、并发/重入。预期抓 K1/G1 类逻辑残漏。
2. **spec 符合度**（explore 型）：以 spec §3.1–§3.6 逐条建账，每条给出"代码落点 + 测试格证据 + 缺口判定"。预期抓"实现了但语义偏移"类（如 hosted、规范序、诊断位置）。
3. **对抗性攻击**（coder 型）：写对抗 C 用例实跑我的编译器试图打破断言（逗号表达式取址、musttail/invoke、信号/构造器混合、宏内 header 行位置、-O0/-O2/-Os/-flto）。预期抓测试矩阵盲区。
4. **证据真实性抽查**（explore 型）：对照 tests/results 原始日志核验 assertions.csv 每行声明，查"声明 pass 但日志不支持"。预期抓 R13 级真实性风险（自查自纠）。

串并行裁定：并行（四者无依赖；且并行可比性本身是交叉复核）。BLOCKER/MAJOR 闭环后才进 Phase 2。原始 prompt 与原始反馈存 docs/review/phase_1_review_result.md。

## 6. R2 GNU89 note 修复（决策 D1-6）

问题：`note_c99_inline_fallback_gnu89` 在 `DiagnosticSemaKinds.td` 中尝试加 `InGroup<C99InlineFallback>` 时触发 `clang-tblgen` 断言：`Note can't be in a DiagGroup`；去掉 group 后 standalone note 不打印（无其它 diagnostic 时 `Diags.Report(note)` 不被输出）。

候选验证：通过临时 `warn_c99_inline_fallback_inventory` 调试确认 GNU89 分支入口和候选函数 `f` 均正确，standalone note 在 warning 之后才打印。

修复：将该诊断从 `Note` 改为 `Warning`，保持原消息不变，纳入 `C99InlineFallback` 组并 `DefaultIgnore`：
```
def note_c99_inline_fallback_gnu89 : Warning<
  "C99 inline fallback is a no-op with GNU89 inline semantics; "
  "inline function %q0 is a candidate">,
  InGroup<C99InlineFallback>, DefaultIgnore;
```
规格影响：spec 写的是 "note"，但受限于 Clang TableGen 不支持 Note 入 warning group；实现上降级为 Warning 以在 `-Wc99-inline-fallback` 开启时受控输出。测试 runner 仅按消息内容计数，结果等效。此偏差已记入 `docs/design_changes/conflict_log.md`。

验证：`bash tests/runners/run_phase1_additions.sh` 全 12 格 pass；`bash tests/runners/run_r7_r5_resident_regressions.sh` 10 套件 pass（含 known baseline gcc14 weak_inline 13/14）。

## 7. 对抗性评审占位补完（2026-08-04）

对抗性 subagent 输出的 `docs/review/phase_1_review_adversarial.md` 为占位模板（执行摘要/新发现/统计均未填入），未对 24 个 FAIL 做分级解释。基于其原始日志与 CSV 独立复核：
- `j2_decl_call_def` GCC：警告实际存在，subagent 误判路径/日志。
- `b1_f_of_f`：用例本身 C 类型错误（`f` 不是函数指针）。
- `b3_g_f_call`：provider 与用例重复定义 `pick`，harness 冲突。
- `d4/d5/d6` pragma weak / weak redecl：有无 flag 行为一致，正确识别 weak 并跳过 fallback；"UND f missing" 是 Clang 基线对 weak inline 直接 emit WEAK 定义的行为，属 spec §3.8 基线差异。
结论：24 个 FAIL 全部非实现缺陷，105 PASS / 2 ENV 符合契约。完整复核见 `docs/review/phase_1_review_adversarial_followup.md`。
