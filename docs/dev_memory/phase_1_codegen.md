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
