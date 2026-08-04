# Phase 1 spec 符合度审计报告（§3.1–§3.7 + 工单 PR-1）

- 审计日期：2026-08-04；审计人：spec 符合度审计 subagent（只读 + 本文件）。
- 审计对象：`llvm/` 与 `gcc/` 工作区**未提交改动**（R6 基线 + Phase 1 全部）：Clang 6 文件 +266 行，GCC 5 文件 +353 行。
- 唯一设计依据：`docs/llvm_optimize_docs/c99-inline-fallback-spec-v1.6-final.md`（= v1.6-final-r7）；工单：`docs/llvm_optimize_docs/m1-workorder-v2.md` PR-1 节。
- 测试证据：`tests/results/` 各套件（x86_64 移植版 runner，映射表 `tests/README.md`）+ 本审计用构建产物（`build/llvm-r6/bin/clang` 21.1.1、`build/gcc-r6/install/bin/gcc` 14.2.0）在 /tmp 做的行为探针。
- **证据新鲜度链**：源码 mtime（CodeGenModule.cpp 07-27 13:53 / c-decl.cc 14:25）< 编译器二进制 mtime（clang 14:09 / gcc 14:29）< 结果 mtime（r7-targeted 14:31 … warning-matrix/parity 14:52）→ `tests/results/` 证据对应当前被审 diff，链条完整。
- 判定口径：符合 / 部分符合 / 不符合 / 无证据；缺口按 [BLOCKER]/[MAJOR]/[MINOR] 分级。**本审计未发现 BLOCKER。**

---

## §3.1 选项（三选项同名同义；C++ 静默 no-op）

| 义务 | 代码落点 | 测试证据 | 判定 |
|---|---|---|---|
| `-fc99-inline-fallback` 注册、默认 off | Clang `Options.td` defm BoolFOption DefaultFalse + `LangOptions.def` LANGOPT(C99InlineFallback) + 驱动 `Clang.cpp` addOptInFlag；GCC `c.opt` `fc99-inline-fallback … Var(flag_c99_inline_fallback)` | 全套件 -f 列；实测 -O0 产物双侧 `f.c99if` WEAK HIDDEN COMDAT | 符合 |
| `-Wc99-inline-fallback` 注册、默认 off、可独立使用 | Clang `DiagnosticGroups.td` DiagGroup + 3 个 DefaultIgnore 诊断；GCC `c.opt` `Wc99-inline-fallback … Warning` | 告警矩阵 62/62（纯 -W 列独立生效） | 符合 |
| `-Wc99-inline-static` 注册、默认 off | **双侧均未注册**（实测：Clang C/C++ 均报 unknown-warning-option；GCC C 硬错 unrecognized） | 无（不存在） | 不符合 [MINOR]——工单 PR-2#3 明示"R7 patch 未含，本 PR 新增"，属排期内缺口；但 PR-1#1 "三选项均含不产生 unknown-warning-option 诊断"的字面与之有张力，建议工单级澄清 |
| C++ 静默 no-op（Clang 侧，已注册两选项） | `Options.td` ShouldParseIf<!cplusplus.KeyPath>（同 gnu89_inline 既有模式）；`finalizeC99InlineFallbacks` 对 CPlusPlus 早退（CodeGenModule.cpp:2484） | 本审计实测：`clang++ -fc99-inline-fallback -Wc99-inline-fallback -Werror -fsyntax-only` 零诊断 exit 0 | 符合（限已注册两选项；第三选项随上条） |
| C++ 静默 no-op（GCC 侧） | `c.opt` 两选项均标 `C ObjC` 语言限定 → 按 GCC 选项机制，C++ 模式必发 "valid for C/ObjC but not for C++" 警告（本机 g++ 对同类选项 `-Wc99-c11-compat` 实测复现该类诊断）；本构建无 cc1plus，无法对本特性直接实证 | 无（CASES_INDEX 已将 "C++ 三选项含 -Werror" 列 MISSING，属 PR-3 资产义务） | 不符合 [MAJOR]——对 §3.1 "C++ 静默" 义务的可预见偏差；GCC 正式化虽属 M4，但被审 diff 即如此，须以 spec §8 "C++ 三选项静默正式化" 新增面在 M4 闭合 |
| spike 临时 flag 别名移除 | 双侧树内 grep `spike` 零命中；diff 仅含最终拼写，无别名残留 | — | 符合（vacuous，无可移除项） |

## §3.2 分类层（自上而下首条命中）

| 义务 | 代码落点 | 测试证据 | 判定 |
|---|---|---|---|
| R0 main 显式排除（物理强制，非依赖既有诊断） | Clang `Def->isMain()`（已验 Decl.cpp:3352 自含 `!Freestanding`，hosted 语义 ✓）；GCC 双点排除：`start_function` 候选位条件 `!MAIN_NAME_P` + 终局 `c99_inline_fallback_candidate_p` 同查 | r7-targeted `main_normal` 双侧 pass（explicit_main_exclusion）；`main_plain`/`main_recursive` 4 记录格按 §3.8④ 冻结期望 pass-as-record | 符合。GCC `flag_hosted` 配对 = spec 明示 M4 项，非 Phase 1 义务 |
| R1 gnu_inline 语义不变；Clang 显式 GNUInlineAttr redecls 检查 | Clang `hasC99InlineFallbackAttr<GNUInlineAttr>(FD)` 遍历 redecls ✓（PR-1 钉死项）；GCC 既有翻转（c-decl.cc:10531 区域 `DECL_EXTERNAL = !DECL_EXTERNAL` + grokdeclarator `(csc_extern)==flag_gnu89_inline`） | r5-gnu-inline-fortify 6/6（plain/extern 双变体 + `_FORTIFY_SOURCE` 真 header 集成零命中） | 符合 |
| R2 gnu89 → flag no-op | Clang `LangOpts.GNUInline` 早退（Options.td:2866 默认 `!c99 && !cplusplus`，`-std=gnu89` 与 `-fgnu89-inline` 均覆盖 ✓）；GCC `flag_isoc99 && !flag_gnu89_inline` 门 | r7-r5-resident-regressions 10/10 含 gnu 系格 | 符合（no-op 本体） |
| R2 TU 内有候选时一条 note | **双侧均未实现**（实测：`-std=gnu89 -fc99-inline-fallback -Wc99-inline-fallback` 候选在场，双侧零诊断） | 无 | 不符合 [MAJOR]——工单 PR-1#2 明列 "R2 note"，spec §8 M1 新增面同列；无测试断言兜底 |
| R3 文件作用域 extern/非 inline 声明翻转 → 不变；块作用域不参与 | Clang `isInlineDefinitionExternallyVisible()`（Decl.cpp:4011；`RedeclForcesDefC99` 仅文件作用域、排除 implicit，块作用域不参与 ✓）+ `GVA_AvailableExternally` 双闸；GCC DECL_EXTERNAL 翻转（grokdeclarator c-decl.cc:8140 区域 + merge_decls）+ 终局 `DECL_EXTERNAL` 闸 | r7-targeted `r3_order_before/after/extern_before` 双侧 6/6 | 符合（§3.8① 块作用域基线分歧为冻结记录，不在改写面） |
| R4 static inline → 不变 | Clang `!Def->isExternallyVisible()` 排；GCC `TREE_PUBLIC` 排 | 地址/告警矩阵全绿覆盖 | 符合 |
| R5 其余 = C99 inline definition（有函数体）→ 叠加层 | Clang `FD->hasBody(Def)`；GCC `DECL_INITIAL != NULL_TREE` | 同上 | 符合 |
| R8 生效态 weak（含 pragma）/alias/ifunc/used/constructor/section/字面 visibility（三取值）→ 退出 + 专项 exclusion | Clang：WeakAttr/AliasAttr/IFuncAttr/UsedAttr/ConstructorAttr/SectionAttr 经 redecls 遍历，VisibilityAttr 取显式非 implicit（任意取值 ✓），pragma weak 经 TU-final 落地被 redecls 覆盖；GCC：`DECL_WEAK`（生效态，覆盖 pragma 与被接受属性）+ `lookup_attribute` 六项 | r4-attribute-matrix 14 格：13 pass + `gcc,weak_attr` 1 行为冻结已知记录（GCC 拒 weak-on-inline → 生效态非 weak → 照常兜底；resident 汇总记 `known_baseline_gcc14_weak_inline_13_of_14`，与 CASES_INDEX 一致） | 符合 |
| `always_inline`/`noinline` 不在 R8 清单 | 双侧检查清单均无此二项 | 属性矩阵 | 符合 |
| R9 取地址退出：逐 Use、≥1 直呼前提、retention 豁免、VM-sizeof 计入 | Clang Release 末 `hasOnlyC99InlineFallbackDirectCalls`/`hasC99InlineFallbackRuntimeNonCallUse`：逐 Use `CallBase::isCallee(&U)`（参数位 = 非调用 use ✓）、`use_empty→false`（≥1 直呼 ✓）、`llvm.used`/`llvm.compiler.used`/`llvm.global.annotations` 豁免（含常量链递归 + Visited 防环 ✓）；VM-sizeof 由 IR use 物化自然计入（CodeGen 单口径） | r5-release-matrix 8/8、r7-release-finalization 12/12、r5-unevaluated 16/16、r7-vla-matrix 48/48、r4-address-matrix 44/44（`&f` 跨 TU 恒等运行时断言，P0 回归） | 符合 |
| R9 GCC = 前端 TU 级引用计数 | `build_external_ref` 全引用 + `build_function_call_vec` 直呼（括号直呼有 `parenthesized_direct` 格）；sizeof/typeof 暂存 `c99_inline_fallback_maybe_uses`、`pop_maybe_used` 按 VM 提交/丢弃；`_Generic` 选中支按出现次数 walk（解析期 `in_generic_association` 抑制、未选中支不计） | r4-gcc-reference-accounting 4/4、r5-unevaluated 16/16、r7-vla-matrix 48/48（sizeof_vla/typeof_vla 全 exit 且保留 external f）、r7-baseline-differences 4/4（§3.8③ 双向记录格） | 符合 |
| R9 判据边界（汇编名级引用不在其列） | 双侧均未对 asm 字符串引用建模（保持基线响亮失败语义） | r7-targeted `alias_non_candidate` 双侧 pass | 符合 |
| 叠加原因集合规范固定序（weak/visibility/alias/ifunc/used/constructor/section/address-taken） | Clang `getC99InlineFallbackAttributeExclusions` 推送序 + address-taken 末位；GCC `c99_inline_fallback_blocking_reasons` 同序 —— 逐行比对一致 | r5-reason-matrix 6/6（`weak+address-taken` 等组合集双侧一致） | 符合 |
| R6/R7a/R7b（`-Wc99-inline-static` 全套、退出后照发） | 未实现（随第三选项） | 无 | 不符合 [MINOR]——工单 PR-2#3 排期内缺口 |

## §3.3 兜底 linkage（D1b linkonce_odr）

| 义务 | 代码落点 | 测试证据 | 判定 |
|---|---|---|---|
| Clang `LinkOnceODRLinkage`（GVA_DiscardableODR 通道） | `applyC99InlineFallbackAttributes`：setLinkage(LinkOnceODR) + Hidden + `getOrInsertComdat(新名)` | r5-linkage-lto `D1b_linkage` 行：`define linkonce_odr hidden i32 @tiny.c99if` | 符合 |
| GCC `make_decl_one_only` comdat；ELF 层同形（weak hidden comdat） | 改写五步（见 §3.7） | 本审计实测 -O0：双侧 `f.c99if` WEAK HIDDEN FUNC + COMDAT group key `f.c99if` 逐字节同形 | 符合 |
| 内联性保证（兜底体与基线同等可内联） | linkonce_odr discardable 语义 | r5-inline-parity 6/6：decision_diff=0、`.text` 差值 0、`c99if_on`=0 | 符合 |

## §3.4 重命名兜底与改写机制（"钉死"细节逐条）

| 义务 | 代码落点 | 测试证据 | 判定 |
|---|---|---|---|
| 候选按原名正常 emit，不预建重命名定义 | Clang `shouldEmitFunction` 中 `shouldUseC99InlineFallback` 强制原名发射（位于 O0 拦截之前 ✓）；GCC 候选正常编译、终局改名 | release/address 矩阵 | 符合 |
| `Release()` 中、全部用户与元数据完成后、visibility 终结检查之前 | CodeGenModule.cpp:1563 `finalizeC99InlineFallbacks` 位于 EmbedObject 之后、"Set visibility from DLL storage class" 段之前（diff 上下文验证） | r7-release-finalization 12/12（晚 deferred/晚取地址/annotate/coverage 元数据收尾无原名残留） | 符合 |
| 原地 `setName(<原名>.c99if)`，无 RAUW/删除/回滚 | 仅 setName + linkage/visibility/comdat，无 replaceAllUsesWith | 同上（自递归/互递归 users 天然跟随） | 符合 |
| comdat group key = 重命名后字符串 | Clang setName 之后 `getOrInsertComdat(Fn->getName())`；GCC `change_decl_assembler_name` 先于 `make_decl_one_only`（key 取新名） | 实测 group key = `f.c99if` 双侧一致；T16 混链全模式 pass | 符合 |
| 双侧逐字节一致名（共享常量） | 双侧均为 `<assembler 名>.c99if`（asm label 场景同取 asm 名） | r4-address-matrix mixed_gcc_clang/mixed_clang_gcc × bfd/lld 全 pass；r7-t16c 4/4 | 符合 |
| audit 告警于改名提交时发出 | Clang setName+apply 之后发 `warn_..._emitted`；GCC 五步之后发 | 告警矩阵 fW 列 audit=1 | 符合 |
| 同 TU 碰撞硬错，禁数字后缀逃逸 | Clang `err_c99_inline_fallback_collision`（getNamedValue 预查）；GCC 无前端预查，落汇编器重复符号硬错 | r7-targeted `asm_collision` Clang pass（hard_error_no_numeric_suffix）；本审计实测 GCC：汇编器 `Error: symbol 'f.c99if' is already defined` exit 1（响亮） | 符合（形态异：前端错 vs 汇编器错，均响亮；冻结断言集仅含 Clang 格，GCC 格为本审计实测补充） |
| "本步之后任何收尾只允许引用重命名定义" | 机制保证（同一 Value 改名） | r7-release-finalization 12/12 负向断言无原名残留 | 符合 |
| 威胁模型 T21 碰撞扫描 | — | t21-scan：baseline（两工具链安装树 47 ELF）`.c99if` 零命中；inventory（results 576 ELF）236 符号全在 `.symtab`、readelf 零错误 | 符合 |

## §3.5 明示语义偏离（在实现/测试中的体现）

| 义务 | 体现 | 测试证据 | 判定 |
|---|---|---|---|
| divergent body 任选合并（非 LTO/ThinLTO/full LTO） | linkonce_odr + comdat 语义 | r5-linkage-lto 8/8（三模式 linkage/选中体/运行值/地址恒等） | 符合 |
| 符号级可观测性（.symtab 可见、不入 .dynsym） | hidden visibility | t21-scan inventory 236 符号全 `.symtab`；`.so` 内呈 LOCAL（hidden 语义落地） | 符合 |
| 全部告警 pre-LTO 发出并归因原始 TU | 诊断于 CodeGen/前端 TU 末发出，位置 = 定义 decl | 告警矩阵诊断文本含 `file:line` | 符合 |
| R7a 传递状态风险警文 | 随 `-Wc99-inline-static` 未实现 | 无 | 排期 PR-2 [MINOR]（同上，不重复计） |
| 跨 DSO 地址不唯一 / interposition 失效 | hidden + comdat 机制层面成立；spec 未列专项格 | — | 符合（机制层） |

## §3.6 warning 双模式

| 义务 | 代码落点 | 测试证据 | 判定 |
|---|---|---|---|
| 盘点（仅 -W）：TU 末，扫描 = 分类层 R5 全集，R8/R9 退出项带原因注记照常入盘点 | Clang `warn_..._inventory`（%1 带原因文本）；GCC `maybe_warn_c99_inline_fallback_inventory`（`(excluded: …)` 注记）；均 TU 末 | 告警矩阵 62/62：W 列 inventory=1 且 weak/visibility/used/address-taken 各场景注记正确 | 符合 |
| 审计（-f+-W）：仅实际改写项、改名提交时告警 | 见 §3.4 audit 时点 | fW 列 pure_call referenced：audit=1 | 符合 |
| 同开审计抑制盘点 | 双侧 -f 时 inventory 路径关闭（Clang else 分支；GCC `!flag_c99_inline_fallback` 门） | fW 列 inventory=0 | 符合 |
| exclusion 照发不去重 | 双侧 -f 时 exclusion 独立发出 | fW 列 address_taken/weak/visibility/used：excluded=1 | 符合 |
| unreferenced 任何模式不告警 | Clang `Referenced` 闸（无 IR use → 静默）；GCC `C_DECL_USED` 闸 | 告警矩阵 unreferenced 全场景（W/f/fW × 双侧）pass；r7-targeted `unreferenced` 双侧 not_emitted | 符合 |
| 诊断位置 = header 定义行（宏展开取 header 内展开点） | Clang `Def->getLocation()` / GCC `DECL_SOURCE_LOCATION(decl)` —— 定义在 header 即 header 行，机制成立 | 62 格断言诊断含定义处 file:line；**但全部 fixture 定义在 .c 内，无 header 内定义 + 宏展开专项格** | 部分符合 [MINOR]——机制符合，专项证据缺；CASES_INDEX 未将其列 MISSING，§5 全量落地属 PR-3，建议 PR-3 补一格 |

## §3.7 GCC 侧机制要点

| 义务 | 代码落点 | 测试证据 | 判定 |
|---|---|---|---|
| 两段式：候选标记于 start_function/pushdecl 后（DECL_LANG_FLAG_8，避 FLAG_7 冲突） | c-decl.cc:10685–10728 候选位条件 + pushdecl 后 `C_DECL_C99_INLINE_FALLBACK_CANDIDATE`（c-tree.h DECL_LANG_FLAG_8，注释说明与 CONSTEXPR 的 VAR_DECL 位不冲突） | 全 GCC 格 | 符合 |
| 终局改写于 check_inline_statics 之后、finalize_compilation_unit 之前 | `check_inline_statics` 在 `pop_file_scope`（c-decl.cc:1516）→ `c_parse_final_cleanups` → `c_write_global_declarations_1` 内 `maybe_warn/maybe_apply`（wrapup 之前）；cgraph finalize 在其后 | — | 符合 |
| 判据四条件：候选位 ∧ DECL_EXTERNAL 仍置位 ∧ DECL_INITIAL 非空 ∧ R9 通过 | `c99_inline_fallback_candidate_p`（候选位 + DECL_INITIAL + DECL_EXTERNAL + TREE_PUBLIC + !DECL_ARTIFICIAL + !MAIN_NAME_P）+ reasons/直呼前置于 maybe_apply | r3 序三形态 6/6 | 符合（外加 ≥1 直呼前置闸，与 R7 P1 修复一致） |
| 改写五步定序（改名 → 清 EXTERNAL → one_only → hidden → COMDAT=1） | `maybe_apply_c99_inline_fallback` 五步逐行对序一致；audit 告警在五步之后 | GCC 各套件 | 符合 |
| R9 = 前端引用计数；TREE_ADDRESSABLE 不用 | 见 §3.2 R9 行；全树 grep 无 TREE_ADDRESSABLE 用于本判定 | reference-accounting 4/4 | 符合 |
| 查询谓词零副作用（mark_address_taken 仅在 apply 路径） | `has_noncall_reference_p`/`has_direct_call_p` 纯读 map；`mark_address_taken` 仅在 `maybe_apply`（-f 路径） | 纯 -W 字节一致：`warning_equivalence.sha256` 双侧 baseline.o 与 warning.o 哈希相同；r7-targeted `sizeof_warning_only` 双侧 pass | 符合 |
| flag×PCH 响亮报错（sorry/error） | 未实现：PCH 路径仅 `c99_inline_fallback_finalize_references()` 后静默早退 | 无 | 不符合 [MINOR]——spec 明示该守卫归属工单 PR-2/M4（"勿以现在时理解为既有守卫"）；未发现任何 Phase 1 材料宣称其为既有守卫，口径正确 |

## 工单 PR-1 出口判据

| 判据 | 证据 | 判定 |
|---|---|---|
| R7 全套常驻回归重跑全过 | r7-r5-resident-regressions 10/10 汇总全绿；明细：地址 44/44、VLA 48/48、告警矩阵 62/62 + unevaluated 16/16、Release 收尾+元数据 12/12、r5-release-matrix 8/8、attribute 13+1 冻结记录、reason 6/6、reference-accounting 4/4、linkage-lto 8/8、gnu-inline-fortify 6/6、T16c 负向 4/4、r7-targeted 33 pass + 4 记录格、baseline-differences 4/4 | 符合。注：工单写"告警 76"，本环境现行口径 62+16=78，与 CASES_INDEX 引用 `r7b/artifacts/resident-summaries/warning-62.csv` 一致（R7b 后口径），非缺口 |
| 体积断言：全内联 → `.c99if` = 0 | parity `c99if_on`=0 全 6 行（真实 corpus：extendsfdf2/extendhfsf2/truncdfsf2 × O2/Os）；linkage-lto `fully_inlined` O2/Os 双侧 4 行 | 符合（N-K7 验收口径达成） |
| 证据对应当前被审 diff | 新鲜度链（源码 < 二进制 < 结果 mtime）完整；runner 经 `tests/wrappers/` 指向本构建编译器 | 符合 |

## CASES_INDEX MISSING 三项核对（Phase 3 新增资产义务）

| 项 | Phase 1 是否错误宣称覆盖 | 判定 |
|---|---|---|
| T3c 块作用域 | 未宣称。runners 无块作用域 fixture；`docs/dev_memory/phase_1_codegen.md`、`docs/review/design_review_phase_1.md` 均无覆盖声明；CASES_INDEX 标 MISSING | 符合（口径诚实） |
| C23 变体 | 未宣称。runners grep `-std=c2x/gnu2x/c23/gnu23` 零命中 | 符合 |
| C++ 三选项（含 -Werror） | 未宣称。runners 无 C++ 调用；Clang 侧已注册两选项本审计实测 C++ 静默（含 -Werror）；GCC 侧见 §3.1 [MAJOR] | 符合（资产层面）；GCC 实现形态偏差仍在 §3.1 计账 |

---

## 缺口清单（汇总）

- [MAJOR] **R2 note 双侧缺失**：`-std=gnu89`/`-fgnu89-inline` 且 TU 内有候选时应有的一条 note 未实现、无测试（PR-1#2 明文义务；spec §8 M1 新增面）。实测双侧零诊断。建议：补实现 + 断言后再核销 PR-1#2。
- [MAJOR] **GCC C++ 模式非静默**：`c.opt` 选项标 `C ObjC`，C++ 下将发 "valid for C/ObjC but not for C++" 诊断（同类选项经本机 g++ 实证该类诊断必然出现；本构建无 cc1plus 未能对本特性直接实证）。Clang 侧已合规。闭合点 = spec §8 "C++ 三选项静默正式化"（M4）+ PR-3 C++ 零诊断资产。
- [MINOR] **`-Wc99-inline-static` 未注册**（含 R6/R7a/R7b 全套）：PR-2#3 排期内；注意 PR-1#1 "三选项" 字面与 PR-2 排期的文本张力，建议工单修订时消歧。
- [MINOR] **flag×PCH 响亮报错未实现**：当前 PCH 路径静默丢候选位（仅释放计数 map）；spec 明示 PR-2/M4 项，Phase 1 无误宣称。
- [MINOR] **诊断位置 "header 定义行/宏展开" 无专项断言格**：机制（定义 decl 位置）符合，现有 62 格仅覆盖 .c 内定义；建议 PR-3 §5 落地时补 header+macro 格。

## 附：本审计新增的行为探针（/tmp，未写工作区）

1. `clang++ -fc99-inline-fallback -Wc99-inline-fallback -Werror` → 零诊断 exit 0（C++ 静默，Clang）。
2. `clang -Wc99-inline-static`（C 与 C++）→ unknown-warning-option；`gcc -Wc99-inline-static` → unrecognized 硬错（第三选项未注册实证）。
3. `clang/gcc -std=gnu89 -fc99-inline-fallback -Wc99-inline-fallback`（有候选）→ 双侧零诊断（R2 note 缺失实证）。
4. `clang/gcc -std=c99 -O0 -fc99-inline-fallback` → 双侧 `f.c99if` WEAK HIDDEN FUNC + COMDAT group `f.c99if` 同形；`-O2` 全内联后符号消失（体积断言行为再现）。
5. GCC 同 TU `__asm__("f.c99if")` 碰撞 → 汇编器 `symbol 'f.c99if' is already defined` exit 1（响亮报错实证）。
6. 本机 g++ + `-Wc99-c11-compat`（c.opt `C ObjC` 同类选项）→ "valid for C/ObjC but not for C++" 警告（GCC C++ 非静默的类别实证）。

## 覆盖声明

**已逐条核对**：spec §3.1 全部 5 行义务；§3.2 R0–R9 每条判据与落地方式（含 R0 hosted 语义源码实证、R1 GNUInlineAttr redecls、R3 文件作用域双侧机制、R8 六属性+visibility 三取值双侧清单、R9 逐 Use/≥1 直呼/retention 豁免/VM-sizeof 双侧机制）+ 叠加原因集合固定序双侧逐行比对；§3.3 全部；§3.4 全部"钉死"细节（含时序、原地 setName、无 RAUW、comdat key、audit 时点、碰撞硬错、双侧逐字节名）；§3.5 各偏离项的实现/测试体现；§3.6 双模式全部要点；§3.7 全部（两段式、四条件、五步序、前端计数、零副作用、PCH）；工单 PR-1 全部 4 条义务与出口判据；CASES_INDEX MISSING 三项的 Phase 1 宣称核查。

**测试证据核对范围**：tests/results/ 下 16 个套件断言台账全部读取并计数（44/62/16/48/14/6/4/8/8/12/6/4/6/37/10/4，唯一 fail 行 = 冻结已知记录，与 CASES_INDEX 及 resident 汇总口径一致）；关键套件断言明细逐行读（warning-matrix、reason-matrix、unevaluated、vla、parity、release-finalization、targeted、baseline-differences、linkage-lto、reference-accounting）；t21-scan 两份 summary + 抽样 tsv；runner 移植映射表与 &f 恒等运行时断言点抽查；证据新鲜度 mtime 链。

**未及/限制**：①未重跑任何 runner（审计为只读核对既有证据 + 独立探针）；②`tests/results/adversarial/`（60 cases，无断言台账，logs 空）与 `r7-pref-fix-probes/`（115 个原始日志，无 csv）仅作存在性登记，未逐案核对——其无 pass/fail 台账可判；③GCC C++ 行为受环境限制（无 cc1plus）未能直接实证，结论基于 GCC 选项机制的类别实证；④GCC R3 "extern 在后" 的 merge_decls 翻转路径以行为证据（r3_order_after pass）核销，未逐行走读 merge_decls 源码；⑤f.so 内 `.c99if` 呈 LOCAL DEFAULT 的 .dynsym 排除未逐符号核对（t21 inventory 抽样）。
