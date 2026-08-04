# Phase 1 代码质量逐行审计报告（code quality audit）

- 审计时间：2026-08-04
- 审计人：代码质量审计 subagent（只读审计；除本文件外未修改任何文件）
- 审计对象：**全部未提交改动**——`llvm/`（Clang 21，6 文件 +266 行）与 `gcc/`（GCC 14，5 文件 +353/-2 行）的 `git diff` 全文
- 对照契约：`docs/llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final.md` §3.1/§3.2/§3.4/§3.6/§3.7；`docs/review/design_review_phase_1.md` §1 PR-1 硬性契约清单
- 方法：diff 逐行 + 挂载点上下文源码核对（Clang `CodeGenModule.cpp` Release()/shouldEmitFunction 全文；GCC `start_function`/`merge_decls`/`duplicate_decls`/`pushdecl`/`c_write_global_declarations_1`/`c_parse_final_cleanups`/`c_parser_generic_selection`/sizeof/typeof/alignof 解析路径），并对任务书列出的失效模式逐项构造攻击场景验证

## 0. 总结论

**无 BLOCKER。2 MAJOR（均在 GCC 侧、同一根因：redeclaration 合并的 memcpy 未保留 lang flag）、4 MINOR、9 NOTE。**

核心安全性质成立：
- 双侧均未发现"有真实取地址 use 仍被改写"的地址同一性破坏路径（G1 三轴无破口）；
- Clang 逐 Use `isCallee` 判定、retention 豁免、同 TU 碰撞硬错、Release() 挂点（EmbedObject 后、DLL visibility 收尾前）与 spec §3.4 逐字吻合；
- GCC 引用计数双向配平（直呼 = 引用+直呼双记录）、sizeof/typeof 暂存提交逻辑与 GCC 自有 `pop_maybe_used` 逐行同构、五步改写顺序、`mark_address_taken` 仅在 apply 路径（纯 -W 零副作用承诺成立）、PCH 早退路径 map 释放，均符合 spec §3.7 与 PR-1 清单第 9 条全部子项。

两个 MAJOR 均为**安全方向**的失败（退回基线行为，不产生错误代码），但会造成保护静默缺失 / 诊断静默丢失，且触发形态是合法 C99 代码，必须在 Phase 1 出口前修复或正式降级为已知限制。

---

## 1. [MAJOR] F-01（GCC）：候选标志位被"定义之后的 redeclaration"合并清除 → 合法 C99 inline definition 静默失去兜底

- 位置：标志设置 `gcc/c/c-decl.cc:10724-10729`；清除机制（既有代码）`gcc/c/c-decl.cc:3092-3105`（`merge_decls` 末尾 `memcpy(newdecl→olddecl)` 全量覆盖 `tree_decl_common`，含 `lang_flag_8`）；对照样板 `gcc/c/c-decl.cc:3064-3066`（`TREE_USED` 在 memcpy 前显式合并，`C_DECL_C99_INLINE_FALLBACK_CANDIDATE` 无此待遇）。
- 机制：`pushdecl` 对重复声明保留旧节点（`c-decl.cc:3374` 附近，`duplicate_decls` 返回 true 后 `return b_use->decl`），新节点 memcpy 进旧节点后被 `ggc_free`。`DECL_LANG_FLAG_8`（`gcc/tree.h:2910`，在 `tree_decl_common` 内）位于 memcpy 覆盖区。定义先、任意 inline 再声明后，旧节点（带标志位的定义）被新节点（标志位=0）覆盖 → 标志清零。终局 `c99_inline_fallback_candidate_p`（`c-decl.cc:13407`）因标志缺失直接否决。
- 触发场景（合法 C99）：
  ```c
  inline void f(void) { }    /* 候选位置位 */
  inline void f(void);       /* 再声明 → merge memcpy 清标志 */
  void g(void) { f(); }      /* 唯一直呼 */
  ```
  TU 末：不改写、不告警（连 inventory 都不发），UND 风险原样残留——正是本机制要防的事故形态，且完全静默。
- 连带影响：定义之后再声明**附加 R8 属性**的形态（`inline void f(){}` 后 `inline void f() __attribute__((used));`）同样因标志清零走不到 R8 排除检查，exclusion warning 静默丢失（排除本身因候选否决而"碰巧正确"，但诊断义务未履行）。
- 注意：`extern`/非 inline 再声明路径不受此 bug 影响——`merge_decls:2934-2944` 的 C99 翻转会先清 `DECL_EXTERNAL`，`candidate_p` 双条件兜底，分类语义仍正确（已逐路径核对 grokdeclarator 8145-8149、merge 2934-2971、memcpy 3045-3105）。
- 建议：仿照 3064-3066 的 `TREE_USED` 合并，在 `merge_decls` memcpy 前加 `C_DECL_C99_INLINE_FALLBACK_CANDIDATE (newdecl) |= C_DECL_C99_INLINE_FALLBACK_CANDIDATE (olddecl);`；或更稳妥——终局判定时放弃粘性标志位、从 decl 终态位（inline/DECL_EXTERNAL/TREE_PUBLIC/DECL_INITIAL）重新推导候选资格。补一条 DejaGnu：inline 定义后接 inline 再声明 + 唯一直呼，断言改写发生。

## 2. [MAJOR] F-02（GCC）：`C_DECL_USED` 同机制被清除 → "先声明、早期调用、后定义"形态全部 -W 诊断静默丢失

- 位置：`C_DECL_USED` = `DECL_LANG_FLAG_5`（`gcc/c/c-tree.h:102`），同处 memcpy 覆盖区；设置点 `gcc/c/c-typeck.cc:3174-3175`；消费点 `gcc/c/c-decl.cc:13434`（inventory 门控）、13471/13490（exclusion/audit 告警门控）。
- 机制：声明在前、调用在中、定义在尾时，调用把 `C_DECL_USED` 记在旧节点上；定义抵达时 merge memcpy 用新节点（=0）覆盖旧节点 → 标志清零。引用计数 map 以节点指针为键、旧节点幸存，故**改写判定不受影响**；丢失的只是全部三类告警（inventory/audit/exclusion 均以 `C_DECL_USED` 为门控）。
- 触发场景：
  ```c
  inline void f(void);
  void g(void) { f(); }      /* C_DECL_USED=1 记在声明节点 */
  inline void f(void) { }    /* merge memcpy → C_DECL_USED=0 */
  ```
  纯 -W 模式 inventory 漏报；-f+-W 模式改写发生但 audit 告警缺席。spec §3.6 双模式告警矩阵对该形态失信。阶段 1 交付物就是盘点台账，漏报直接损害交付物完整性。
- 备注：此 memcpy 清除在基线 GCC 中即存在，但基线无消费者踩中（`used but never defined` 检查要求 `DECL_INITIAL==NULL`，不会经过定义合并），故不属基线回归，仅咬伤新特性。
- 建议：同 F-01 合并修复——memcpy 前补 `if (C_DECL_USED (olddecl)) C_DECL_USED (newdecl) = 1;`。补 DejaGnu：前置声明 + 前置调用 + 尾置定义，断言 inventory/audit 告警照常。

## 3. [MINOR] F-03（GCC）：嵌套 `_Generic` 位于"先解析后被淘汰的 default 支"时计数泄漏 → 过改写/误告警

- 位置：`gcc/c/c-parser.cc:10356-10364`（`match` 对 default 支恒为 true → 解析 default 支时不加 `c_inhibit_evaluation_warnings`）、10448（仅对选中支 walk 计数）；`gcc/c/c-typeck.cc:3062-3071`。
- 机制：`_Generic(x, default: _Generic(y, int: f(), default: 0), int: 1)` 且 x 匹配 int——外层 default 支解析时 `c_inhibit==0`，内层 `_Generic` 完成时其选中支 walk 立即计数（f 引用+直呼各 1）；外层最终选中 int 支，外层 walk 不涉及 f。净效果：f 被记为"有引用且有直呼"，实际零引用。
- 后果：-f 模式对零真实引用函数多产出一个 `.c99if` 兜底（良性膨胀，无正确性问题）；-W 模式对实际未引用函数误发 inventory（违反 §3.6 "unreferenced 不告警"的字面，但属嵌套 default 的死角形态）。
- 建议：可接受为已知限制（形态 exotic、方向安全）；若要闭合，让 `c99_inline_fallback_record_generic_selection` 的 walk 结果同样暂存、待外层选中确定性成立后再提交，或在外层 default 支解析时也置抑制位。建议至少入记录格。

## 4. [MINOR] F-04（GCC）：直呼判定为纯语法形态，`(*f)()` / `(&f)()` / 强转调用仅计普通引用 → 保守过退出

- 位置：`gcc/c/c-typeck.cc:3460-3478`（`fundecl` 仅在 `TREE_CODE (function) == FUNCTION_DECL` 直形态下取得）。
- 机制：`(*f)()`（INDIRECT_REF 包裹）、`(&f)()`（ADDR_EXPR）、`((void(*)(void))f)()`（类型转换节点）均不进入直形态分支 → 只经 `build_external_ref` 计普通引用 → `references > direct_calls` → 判 address-taken 退出。
- 评估：spec §3.2 明示"保守过判（过退出）为允许行为"，方向安全（退回基线绑定）；但这类写法在真实代码中存在，保护面有损失。Clang 侧为 IR 级 `isCallee` 判定，同形态会正常改写——构成 §3.8③ 式双侧差异新形态。
- 建议：不阻塞；按 §3.8③ 惯例补记录格冻结每侧期望。若后续要收窄，可在 hook 前对 `function` 做一层 `STRIP_NOPS`+INDIRECT_REF/ADDR_EXPR 解包。

## 5. [MINOR] F-05（GCC）：`_Generic` 控制表达式（selector）中的引用被计数，按 C11 6.5.1.1p3 属不求值语境 → 保守过退出

- 位置：selector 在 `gcc/c/c-parser.cc:10290` 之前正常解析，无抑制位；`build_external_ref` hook（`c-typeck.cc:3181-3184`）照常计数。
- 评估：selector 只求型不求值，按 §3.2 "不求值语境的引用不触发退出"本不应计入；但同条又允许保守过判，且 §3.8③ 先例（GCC 对已求值被丢弃构造退出）与此同向。记录缺口而非缺陷。
- 建议：入记录格；如需精确，可在 selector 解析段置 `c99_inline_fallback_in_generic_association` 同款抑制位。

## 6. [NOTE] 汇总（均不阻塞；标注归属）

- **F-06（GCC，M1/M4 归属核对）**：同 TU `.c99if` 碰撞无前端诊断——`change_decl_assembler_name`（`c-decl.cc:13482-13484`）后同名冲突将以汇编器 duplicate-symbol 错误收场，响亮但非规范化硬错。R7R 裁决"碰撞诊断项归属 M1/M4"，请核对工单覆盖。Clang 侧对照：`err_c99_inline_fallback_collision` 硬错已就位（`CodeGenModule.cpp:2531-2536`），无数字后缀逃逸。
- **F-07（GCC，M1/M4 归属核对）**：flag×PCH 的响亮报错（sorry/error）未实现，spec §3.7 明示为 M1/M4 落地项（R7 基线未含）。PCH 早退路径的 map 释放已正确就位（`c-decl.cc:13622-13626`）。
- **F-08（GCC，M1/M4 归属核对）**：两选项声明为 `C ObjC` 作用域（`c-family/c.opt:452-459`），g++ 下会产 wrong-language 诊断，未达 §3.1 "C++ 静默 no-op"；"R2 gnu89 TU 内有候选时一条 note"亦未实现。两者均在 §8 M1/M4 新增面清单内。Clang 侧对照：`ShouldParseIf<!strconcat("!", cplusplus.KeyPath)>`（Options.td）+ `finalizeC99InlineFallbacks` 的 CPlusPlus 早退，C++ 静默已闭环。
- **F-09（GCC）**：`c99_inline_fallback_finalize_references`（`c-typeck.cc:3102-3114`）不复位 `c99_inline_fallback_maybe_uses` 链表头。单次编译单次收尾无实害（节点在 `parser_obstack` 整堆回收，无泄漏）；与 GCC 自有 `maybe_used_decls` 同等暴露。如未来支持多轮收尾需补复位。
- **F-10（Clang）**：`setVisibilityFromDLLStorageClass` 在 finalize 之后运行（`CodeGenModule.cpp:1571`），启用 `-fvisibility-from-dllstorageclass` 时理论上可覆盖兜底定义的强制 hidden。该选项面向 Windows 目标、GBS ELF 无关，且 spec §3.4 钉死的正是此顺序——仅记录交互面。
- **F-11（Clang）**：PPC musttail 收尾检查在 rename 后按原名 `GetGlobalValue` 查找（`CodeGenModule.cpp:1574-1586`）：查不到 → 报 `err_ppc_impossible_musttail`；基线下该函数有定义同样报此错。诊断结果等价，无行为差。
- **F-12（Clang）**：`target_clones`/`cpu_specific` 多版本属性不在 R8 清单（`CodeGenModule.cpp:2370-2386`），`emitMultiVersionFunctions`（968 行）产生的 resolver/alias 与改名的交互未经检验。形态 exotic 且 spec 未覆盖，建议入已知限制清单。
- **F-13（Clang）**：retention 链walk 中 `use_empty` 的常量用户按非 retention 处理（`CodeGenModule.cpp:2444-2451`）→ 死常量表达式引用会造成过退出。方向安全，仅记录。
- **F-14（双侧）**：inventory 告警文案不一致——GCC "still requires an external definition"（`c-decl.cc:13443-13450`）vs Clang "may need a fallback external definition"（DiagnosticSemaKinds.td）。§3.2 仅要求原因集合逐字节一致（双侧序均为 weak/visibility/alias/ifunc/used/constructor/section/address-taken ✓）；若台账比对含告警正文，请对齐。

---

## 7. 攻击面覆盖声明（任务书必填项）

以下攻击面均已逐项构造场景并对照源码验证，结论为"正确/安全"，对应上文"无发现"部分：

**Clang 侧（CodeGenModule.cpp:2329-2560 + 1565 + 4532）：**
1. 空 uses：`use_empty` → 不改写不告警 ✓（2410-2412）；GV 为 NULL（未 emit）双侧谓词均安全返回 ✓。
2. 仅 retention 引用（llvm.used/llvm.compiler.used/llvm.global.annotations）：豁免于计数、不视为 referenced ✓（2434-2452 精确名匹配）。
3. 自递归/互递归：同一 Value 对象改名天然跟随；直呼判定通过 ✓。
4. 同 CallBase 多 use（被调位+参数位）：逐 Use `CallBase::isCallee(&U)`，参数位 use 落入非 retention → 否决改写 ✓（2418-2431，R7 修订点）。
5. ConstantExpr/常量聚合链：递归 walk + Visited 防环；非常量用户/具名 GV 用户（全局初始化器）正确判为取地址 ✓；GV 名精确匹配防误豁免 ✓。
6. invoke/callbr：均属 CallBase，isCallee 覆盖 ✓。
7. alias 形态：候选自身 AliasAttr → R8 退出 ✓；防御性分支兜住非 Function GV（2519-2528）✓；字符串级 alias 引用 = spec 明示界外 ✓。
8. 改写时机：Release() 内 EmbedObject(1561) 之后、DLL visibility(1571) 之前；全部具名查找消费者（emitTargetMetadata/MangledDeclNames、coverage、annotations、llvm.used）均在 1565 之前完成 ✓；之后仅存的两处消费者已核验无行为差（F-10/F-11）。
9. `getOrInsertComdat` 时机：`setName` 之后取 `Fn->getName()`，group key = 新名 ✓（2537-2539 → 2399-2404）。
10. 同 TU 碰撞：`getNamedValue` 前置检查 + 硬错 + 不逃生 ✓（2531-2536）。
11. R8 七属性 + R9 判定、规范固定序、redecls 遍历（weak/gnu_inline/visibility 显式属性）✓（2332-2386）。
12. R0 main `isMain()`、R1 GNUInlineAttr、R2 `-fgnu89-inline` flag no-op、R3 extern 翻转（`isInlineDefinitionExternallyVisible` + `GVA_AvailableExternally` 双闸）、R4 static 排除 ✓（2345-2367）。
13. 双模式：纯 -W 盘点（含退出项原因注记）、-f+-W 审计抑制盘点、exclusion 照发、unreferenced 不告警、"Referenced && 无原因 && 非全直呼"组合不可达（逻辑互斥已验证）✓（2478-2560）。
14. `shouldEmitFunction` 挂点：仅作用于 AvailableExternally 通道、-O0 强制 emit 候选体、R8 项不强 emit（基线保持）✓（4522-4533）。
15. C++ 静默：选项层 + finalize 早退双层 ✓。

**GCC 侧（c-decl.cc / c-typeck.cc / c-parser.cc / c-tree.h / c.opt）：**
16. 候选位双点设置（start_function 计算 + pushdecl 后落位，对返回节点置位）✓（10685-10692、10724-10729）；R0 MAIN_NAME_P、R1 gnu_inline 经 10531-10540 翻转 + 终态 DECL_EXTERNAL 双闸 ✓；R3 四方向（extern/非 inline 声明 × 前/后）逐路径核对 merge_decls 翻转 + memcpy 回写成立 ✓（除 F-01 的 inline-再声明形态）。
17. 引用计数配平：build_external_ref 全引用（3181-3184）+ build_function_call_vec 直呼（3474-3478），直呼恒伴生一条普通引用，`references > direct_calls ⟺ 存在非调用引用` 的不变式成立 ✓；自递归双侧各计一次配平 ✓；`f(f)` 参数位经 build_external_ref 多计一条普通引用 → 正确退出 ✓。
18. sizeof/typeof 暂存：`c99_inline_fallback_pop_maybe_uses` 与 GCC 自有 `pop_maybe_used` 逐行同构（层级、提交/丢弃、嵌套 sizeof 降档）✓（3244-3267 vs 3289+）；alignof 永不求值（无 pop 调用点）→ `!in_alignof` 排除正确 ✓（9967-10028 无 pop_maybe_used）。
19. `_Generic`：未选中支解析期 c_inhibit 抑制 + 选中支 walk 按出现次数计数（NULL pset）、CALL_EXPR 直呼与 FN 下降引用配平、嵌套选中支双计但比例保持 ✓（10356-10448、3040-3071）；死角见 F-03/F-05。
20. `?:` 常量假分支：parser 既有 c_inhibit 覆盖（9192-9222）→ 不计数 ✓。
21. 改写五步顺序与 spec §3.7 逐字一致（改名→清 DECL_EXTERNAL→make_decl_one_only→hidden→DECL_COMDAT），改名先于 comdat 化 ✓（13482-13488）；audit 于五步之后 ✓（13490-13493）。
22. `mark_address_taken` 仅在 apply 路径；纯 -W 模式除前端计数外零副作用（无 hash_map 外状态变更）✓（13454-13468）。
23. 生命周期：hash_map 惰性 new、TU 收尾 delete+置空、PCH 早退路径同样释放 ✓（3102-3114、13624、13662）；`--combine` 多 TU 共享 map 但以 decl 节点为键，无跨 TU 串扰 ✓。
24. DECL_LANG_FLAG_8 与 `C_DECL_DECLARED_CONSTEXPR`（VAR_DECL 专用）无冲突（FUNCTION_DECL_CHECK 隔离）✓（c-tree.h:104-108）。
25. 改写相对顺序：c_write_global_declarations_1（13532-13533）在 `finalize_compilation_unit` 之前；`check_inline_statics`（-Wc99-inline-static）为 M1/M4 项，落地时须保持"先 R6/R7b 复核、后改写"的 spec 顺序——集成提醒。
26. 诊断位置：DECL_SOURCE_LOCATION 经 merge memcpy 取定义侧 locus（声明在前形态）✓；Clang 用 `Def->getLocation()` = 定义行 ✓。

**明确未覆盖（声明）：** 实编译验证（本审计为纯静态审计，未构建双侧编译器）；LTO/ThinLTO 下改名后产物的链接行为；多版本属性交互（F-12）；`-fvisibility-from-dllstorageclass` 交互（F-10）。
