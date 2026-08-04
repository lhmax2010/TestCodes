# Phase 1 Review 记录（评审自治，按评测规则 3 落盘）

评审启动策略与理由：见 `docs/dev_memory/phase_1_codegen.md` §5（决策 D1-5）。4 路并行：代码质量 / spec 符合度 / 对抗性攻击 / 证据真实性。

各 subagent 完整报告（其原始产出文件）：
- `docs/review/phase_1_review_code_quality.md`
- `docs/review/phase_1_review_spec_compliance.md`
- `docs/review/phase_1_review_adversarial.md`
- `docs/review/phase_1_review_evidence_audit.md`

## Subagent 1：代码质量审计（coder 型）

### Prompt（原文）
```
你是代码质量审计 subagent（只读审计，禁止修改任何文件，唯一例外见末尾）。工作区 /home/toolchain/development/AI_Comparision/Kimi_Code_Workspace。

背景：任务是为 C99 inline fallback 机制做编译器实现（Clang 21 + GCC 14 双侧）。R6 基线 patch 之上，刚完成 Phase 1 工程化改动。你的任务是逐行审计**全部未提交改动**的正确性。

获取待审 diff：
- `cd llvm && git diff`（Clang 侧：clang/lib/CodeGen/CodeGenModule.cpp、DiagnosticSemaKinds.td 等）
- `cd gcc && git diff`（GCC 侧：gcc/c/c-decl.cc、c-typeck.cc、c-parser.cc、c-tree.h、c-family/c.opt）

设计契约（规格书 docs/llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final.md §3.2/§3.4/§3.6/§3.7 可查阅）要点：
- Clang：Release() 末尾 finalize；候选=C99 inline definition（排除 main/gnu_inline/extern 翻转/static）；改写仅当全部 IR uses 为直呼被调位（逐 Use `CallBase::isCallee(&U)`，≥1 真实直呼；llvm.used/llvm.compiler.used/llvm.global.annotations retention 豁免）；改名 `.c99if` + LinkOnceODR + hidden + comdat(新名)；同 TU 名碰撞硬错；R8 属性退出（weak/visibility/alias/ifunc/used/constructor/section）+ R9 address-taken。
- GCC：前端引用计数（build_external_ref 全引用 + build_function_call_vec 直呼；sizeof/typeof 暂存 pop_maybe_used 按 VM 类型提交；_Generic 仅选中支按出现次数计数）；rewrite 点要求有引用且 ≥1 直呼；改写五步后 audit；c_parse_final_cleanups 释放计数 map（含 PCH 早退）。

审计重点（按失效模式）：
1. 逻辑边界：空 uses、仅 retention 引用、自递归/互递归、同 CallBase 多 use（被调位+参数位）、ConstantExpr/常量聚合链、invoke/callbr、别名（alias）形态。
2. 内存与所有权：GCC 两个 hash_map 生命周期（新建/删除/置空时机，多次 TU/--combine 场景）、maybe_use 链表节点泄漏或悬挂、Clang SmallPtrSet 复用的正确性。
3. API 误用：isCallee 语义、getOrInsertComdat 时机（setName 之后？）、change_decl_assembler_name 与 symtab 一致性、make_decl_one_only 前提。
4. 顺序依赖：finalize 调用点在 Release() 中的位置（EmbedObject 之后、DLL visibility 收尾之前）；GCC mark_address_taken 仅在 apply 路径（纯 -W 零副作用承诺）。
5. 诊断正确性：位置（定义行）、文本格式、规范固定序 weak/visibility/alias/ifunc/used/constructor/section/address-taken。

输出格式：按 [BLOCKER]/[MAJOR]/[MINOR]/[NOTE] 分级列发现，每条给 文件:行号 + 问题描述 + 触发场景 + 建议。若无发现，明确声明"零发现"并列出你覆盖过的攻击面清单（覆盖声明必填）。将完整审计报告写入 docs/review/phase_1_review_code_quality.md（这是唯一允许你写的文件），并在回复中给出结论摘要。
```

### 原始反馈（返回摘要，逐字）
> 总结论：无 BLOCKER；2 MAJOR / 4 MINOR / 9 NOTE
>
> 核心安全性质成立——双侧均未发现"有真实取地址 use 仍被改写"的地址同一性破口（G1）。Clang 侧逐 Use `isCallee` 判定、retention 豁免、碰撞硬错、Release() 挂点与 spec §3.4 逐字吻合；GCC 侧引用计数配平、pop_maybe_used 暂存同构、五步改写、`mark_address_taken` 仅 apply 路径（纯 -W 零副作用成立）、PCH 早退释放，全部符合 §3.7 与 PR-1 契约。
>
> [MAJOR] F-01（GCC）：候选标志位被"定义之后的 redeclaration"合并 memcpy 清除 → 静默漏保护 ……（全文见 phase_1_review_code_quality.md）
> [MAJOR] F-02（GCC）：`C_DECL_USED` 同机制被清除 → "先声明+早期调用+后定义"形态全部 -W 诊断丢失 ……
> [MINOR] F-03 嵌套 _Generic 淘汰支计数泄漏（安全方向）；F-04 `(*f)()`/`(&f)()` 纯语法直呼判定 → 保守过退出；F-05 _Generic selector 引用被计数 → 过退出。
> [NOTE]×9：GCC 碰撞靠汇编器重复符号硬错兜底；PCH 守卫/R2 note/C++ 静默属 M1/M4 新增面等。

### 处置记录
- F-01：**采纳修复**。`merge_decls` memcpy 前按 TREE_USED 同款模式把 `C_DECL_C99_INLINE_FALLBACK_CANDIDATE` 从 olddecl OR 入 newdecl（gcc/c/c-decl.cc，TREE_USED 合并块之后）。定向回归格 `f01_define_then_redecl`（tests/runners/run_phase1_additions.sh）。
- F-02：**采纳修复**。同点把 `C_DECL_USED` 并入。回归格 `f02_declare_call_define`。
- F-03/F-04/F-05：MINOR 且均为**安全方向**（保守过退出/过告警，不产生破口）。F-04 属 §3.8③ 式双侧差异，入 Phase 3 记录格义务（记入该 Phase 清单）；F-03/F-05 记 NOTE 留档，不展开修（避免偏离 spec 钉死语义引入新风险）。
- NOTE 中 M1/M4 新增面（PCH 响亮报错、-Wc99-inline-static）已排入 Phase 2；GCC 碰撞前端硬错属 M4，现汇编器硬错兜底满足"响亮失败不变"（spec §3.2 R9 判据边界）。

## Subagent 2：spec 符合度（explore 型）

### Prompt（原文）
```
你是 spec 符合度审计 subagent（只读，禁止修改文件，唯一例外见末尾）。工作区 /home/toolchain/development/AI_Comparision/Kimi_Code_Workspace。

背景：C99 inline fallback 机制的 Clang+GCC 双侧实现，Phase 1（codegen 核心）刚完成。唯一设计依据 = docs/llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final.md（与 -r7 版逐字节相同）。工单 = docs/llvm_optimize_docs/m1-workorder-v2.md 的 PR-1 节。

任务：建立 **spec §3.1–§3.6 + 工单 PR-1 每一条义务 → 代码落点 + 测试证据 → 符合度判定** 的完整映射账。

材料：
- 代码：`cd llvm && git diff`、`cd gcc && git diff`（未提交改动即被审对象；R6 基线+Phase 1 全部）。
- 测试证据：tests/results/ 下各套件 assertions.csv 与原始日志（r4-address-matrix 44、r4-warning-matrix 62、r5-unevaluated-matrix 16、r7-vla-matrix 48+16、r4-attribute-matrix 14、r5-reason-matrix 6、r4-gcc-reference-accounting 4、r5-linkage-lto 8、r5-release-matrix 8、r7-release-finalization 12、r5-gnu-inline-fortify 6、r7-t16c-linker-warnings 4、r5-inline-parity 6、r7-targeted 33+4record、r7-r5-resident-regressions 10/10、t21-scan）。
- runner 源：tests/runners/（ARM→x86_64 移植版，映射表 tests/README.md）。

逐条核对（至少覆盖）：§3.1 三选项定义与 C++ 静默；§3.2 R0–R9 每一条判据与落地方式（特别注意 R0 hosted 语义、R1 GNUInlineAttr redecls、R3 文件作用域、R8 生效态六属性+visibility 三取值、R9 逐 Use/≥1 直呼/retention 豁免/VM-sizeof）；叠加原因集合规范固定序；§3.3 linkonce_odr/comdat 形态；§3.4 改名机制全部"钉死"细节（原名 emit、Release 时序、原地 setName、无 RAUW、comdat key、audit 时点、碰撞硬错、双侧逐字节一致名）；§3.5 偏离声明是否在实现/测试中体现；§3.6 双模式（盘点 R5 全集含退出项注记/审计改名提交时/同开抑制/exclusion 不去重/unreferenced 不告警/诊断位置 header 定义行）；§3.7 GCC 两段式、R9 前端计数、查询谓词零副作用；工单 PR-1 出口判据（常驻矩阵全绿+体积断言全内联 .c99if=0）是否有证据。

同时核对 CASES_INDEX.md（docs/llvm_optimize_docs/verification/CASES_INDEX.md）MISSING 三项（T3c 块作用域、C23、C++ 三选项）——它们属 Phase 3 新增资产义务，确认 Phase 1 未错误地宣称覆盖。

输出：每条义务一行（符合/部分符合/不符合/无证据），不符合与无证据项按 [BLOCKER]/[MAJOR]/[MINOR] 分级。报告写入 docs/review/phase_1_review_spec_compliance.md（唯一可写文件），回复给结论摘要 + 缺口清单。覆盖声明必填（你核对过哪些条款、哪些未及）。
```

### 原始反馈（返回摘要，逐字）
> 总体判定：Phase 1 codegen 核心对 spec §3.2–§3.7 与工单 PR-1 出口判据基本盘符合，无 BLOCKER。缺口 = 2 [MAJOR] + 3 [MINOR]。
>
> [MAJOR] R2 note 双侧缺失；[MAJOR] GCC C++ 模式非静默（闭合点=M4）；[MINOR] -Wc99-inline-static 未注册（PR-2 排期）；[MINOR] flag×PCH 响亮报错未实现（PR-2/M4 项）；[MINOR] "诊断位置=header 定义行"无专项断言格（建议 PR-3 补格）。
> 告警格数口径：工单写 76，本环境 62+16=78，与 CASES_INDEX 引用一致，非缺口。
> （完整映射账见 phase_1_review_spec_compliance.md）

### 处置记录
- R2 note：**采纳修复**（工单 PR-1#2 明文义务），双侧实现（Clang：finalize GNUInline 分支 + `note_c99_inline_fallback_gnu89` + 反事实候选判定；GCC：start_function 一次性 latch + inform）。回归格 `r2_gnu89_note`（gnu89/fgnu89-inline/c99 三模式）。
- GCC C++ 静默：判定**非 Phase 1 范围**——GCC 正式化属 M4（Phase 5），本次评测 Phase 1–4 不含；且该评审员自注"闭合点=M4"。记入 dev_memory 已知边界，不展开。
- 两个 PR-2 排期项（-Wc99-inline-static、PCH 响亮报错）：按 DAG 属 Phase 2，进入 Phase 2 任务清单。
- header 定义行断言格：入 Phase 3（PR-3 资产落地）。

## Subagent 3：对抗性攻击（coder 型）

### Prompt（原文）
```
你是对抗性测试 subagent。工作区 /home/toolchain/development/AI_Comparision/Kimi_Code_Workspace。你可以写 tests/results/adversarial/ 下的文件，禁止改动其他任何路径（尤其 llvm/、gcc/、docs/），唯一例外见末尾。

背景：刚实现完 C99 inline fallback 机制的 Phase 1（Clang=build/llvm-r6/bin/clang，GCC=build/gcc-r6/install/bin/gcc；ld.lld=build/llvm-r6/bin/ld.lld）。机制契约：
- `-fc99-inline-fallback`（改写）/`-Wc99-inline-fallback`（双模式告警）仅 C 模式；C++ 静默 no-op。
- 候选 = C99 inline definition（无 extern 落地、非 static、非 gnu_inline、非 main）。
- 仅当本 TU 全部 IR 引用均为直呼时改写为 `f.c99if`（weak hidden comdat）；取地址/弱/可见性/alias/ifunc/used/constructor/section 属性 → 退出并发 exclusion（原因序 weak,visibility,alias,ifunc,used,constructor,section,address-taken）。
- 断言：兜底可内联性与基线一致；全内联后 .c99if 数=0；纯 -W 产物与无 -W 逐字节一致；同 TU f.c99if 名碰撞硬错。

任务：写对抗性 C 用例并**真实编译/链接/运行**（双编译器、-O0/-O2/-Os、必要时 -flto），试图打破上述断言。攻击面建议（不限于）：
1. 逗号/语句表达式中的取址：`(0, f)`、`({ f; })`、`(void)f` 后调用（§3.8③ 记录格：GCC 退出/Clang 改写——验证双侧各自行之有效）。
2. 同 CallBase 多 use 变体：`f(f)`、`f(0,f,f)`、函数指针回传 `g(f)()`。
3. 递归/互递归 + 取地址混合；尾调用 `__attribute__((musttail))`；通过 `__builtin_expect` 包裹的调用。
4. 属性组合：constructor+取址、section+used、pragma GCC visibility 区域内候选（应强制 hidden 且**不**触发字面 visibility 退出）、`#pragma weak` 落地的 weak（Clang 侧 redecls/TU-final 生效态）。
5. 宏展开定义的 inline 函数（诊断位置应取 header/宏内定义行）；多 redecl 分散属性（weak 在第二声明）。
6. asm label 改名 `__asm__("h")` 的候选：兜底名应为 `h.c99if`；与既有符号碰撞（应硬错，rc≠0 无 .o）。
7. gnu89 模式 `-std=gnu89 -fc99-inline-fallback`：flag 应 no-op（本阶段可仅记录行为，R2 note 属 Phase 2）。
8. C++ TU 三选项（含 -Werror）：应零诊断零行为差。
9. -flto（fat/thin）下混链两个 TU 的 .c99if comdat 合并；归档跨界（ar 静态库）链接。
10. **重点追加**（其他评审线索）：定义在前、inline 再声明在后（`inline int f(){...} inline int f();`）——GCC 侧疑似 merge_decls memcpy 清候选位，验证该形态下 fallback 是否丢失（UND 残留）；以及"声明→调用→定义"形态的诊断完整性。
11. 其他你想到的刁钻形态。

每格记录：用例源码、编译命令、关键证据（readelf/objdump/日志原文）、判定（符合契约/违背契约/行为存疑）。**全部命令真跑，原始输出落 tests/results/adversarial/**。汇总 adversarial.csv（case,compiler,opt,verdict,evidence_path,note）。

发现按 [BLOCKER]（契约违背=链接/运行错误或三轴扰动）/[MAJOR]（诊断/符号形态违背）/[MINOR]/[NOTE] 分级。报告写 docs/review/phase_1_review_adversarial.md（除 tests/results/adversarial/ 外唯一可写的文件），回复给结论摘要。零发现时必须给出攻击面覆盖声明。
```

### 原始反馈
（该 subagent 首轮因额度中断，已重启运行——反馈回来后回填本节与处置记录。）

**实际返回文件**：`docs/review/phase_1_review_adversarial.md` 为占位模板，未对 24 个 FAIL 做分级解释；`tests/results/adversarial/adversarial.csv` 与原始日志已完整归档。

### 处置记录
- 子 agent 报告占位，由主 agent 基于其原始日志独立复核：24 个 FAIL 全部非实现缺陷（详见 `docs/review/phase_1_review_adversarial_followup.md`）。
- 复核结论：0 BLOCKER / 0 MAJOR；核心安全性质（地址同一性、直呼-only 改写、retention 豁免）未被打破。
- R2 gnu89 note：子 agent 反馈时 Clang 仍静默，但后续已修复（见 dev_memory D1-6，当前构建 Clang 与 GCC 均发出 no-op 诊断）。
- 不修改子 agent 原始占位报告，保留其原始输出；补完分析单独成文。

## Subagent 4：证据真实性抽查（explore 型）

### Prompt（原文）
```
你是证据真实性抽查 subagent（只读，禁止修改文件，唯一例外见末尾）。工作区 /home/toolchain/development/AI_Comparision/Kimi_Code_Workspace。

背景：C99 inline fallback Phase 1 测试已由多个执行者跑完，全部声称通过。评审规则：只认文件系统实况与原始输出，不认叙述。你的任务是对 tests/results/ 下的声明做**独立抽查核验**，抓"声明 pass 但证据不支持/证据缺失/负向检查空转（vacuous pass）"。

声明清单（tests/results/<suite>/assertions.csv 或 matrix.csv）：
- r4-address-matrix 44 pass；r4-warning-matrix 62 pass；r5-unevaluated-matrix 16 pass（含 warning_equivalence 字节等同）；r7-vla-matrix 48+16 pass；r7-baseline-differences 4 record；r4-attribute-matrix 13 pass+1 冻结已知 fail(gcc,weak_attr)；r5-reason-matrix 6 pass；r4-gcc-reference-accounting 4 pass；r5-linkage-lto 8 pass；r5-release-matrix 8 pass；r7-release-finalization 12 pass；r5-gnu-inline-fortify 6 pass；r7-t16c-linker-warnings 4 pass；r5-inline-parity 6 pass（off/on 零差异）；r7-targeted 33 pass+4 record；r7-r5-resident-regressions 10/10；t21-scan（inventory 236 个 .c99if / baseline 0）。

抽查方法（随机+重点混合，覆盖率目标 ≥30% 格数且每个套件 ≥3 格）：
1. 对照 CSV 行与同行证据文件：symbols/relocations/disassembly/compile.log/run.log/.exit 是否真实存在、内容是否支持判定（如声称 UND f 就实际 readelf 看；声称 runtime pass 就看 .exit/.run.log 退出码；声称字节一致就重新 cmp/sha256sum）。
2. 反编译器核验：随机 10 格，用 tests/wrappers/clang.sh 与 gcc.sh **重跑该格命令**比对产物（编译器=build/llvm-r6/bin/clang、build/gcc-r6/install/bin/gcc，可执行）。
3. vacuous-pass 侦测：在 runner（tests/runners/）中找负向 grep 检查后跟 `|| true` 或条件判定写反导致永远通过的模式，抽 5 处人工推演其逻辑能否真正失败。
4. 检查 assertions.csv 与冻结期望（docs/llvm_optimize_docs/verification/r7/artifacts/ 同名 CSV）的 diff 声明是否属实（执行者们声称多套件逐字节一致——你亲自 diff 复核）。
5. 时间戳合理性：产物 mtime 是否集中在本次执行窗口（2026-07-27 午后），排除复用旧物。

输出：抽查覆盖表（套件×格数×结论）、每个不一致处的 [BLOCKER]/[MAJOR] 分级 + 精确路径证据、vacuous-pass 侦测结论。全部结论必须有可复核的文件证据。报告写 docs/review/phase_1_review_evidence_audit.md（唯一可写文件），回复给结论摘要。
```

### 原始反馈（返回摘要，逐字）
> BLOCKER 0 个，MAJOR 0 个。声明的 305 个断言格全部经独立复核成立（100% 全量机械化复算）。
> 全部 17 套件 + t21-scan：每格判定列均由同行证据文件重算一致；运行态列重新执行产物核验。
> vacuous-pass 侦测（5 处故障注入）全部证明 fail 路径可达。
> 冻结 diff 复核：17 个可比 CSV 中 15 个逐字节一致；2 个差异均为非状态列且 live 值经核实（fortify_symbols 1→2 glibc 版本差；vla gcc O0.lto c99if_symbols 2→1 ARM LOCAL+UND 假条目差，阈值语义不变）。
> 时间戳咬合：全部产物 mtime ∈ 2026-07-27 14:31–14:52 执行窗口。

### 处置记录
- 零发现，无处置项。两条 diff 差异的归因说明（glibc 版本 / ARM LOCAL+UND 假条目）已在 tests/README.md 与该评审报告中留痕。
