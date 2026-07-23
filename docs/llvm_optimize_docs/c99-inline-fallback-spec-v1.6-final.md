# C99 Header Inline Fallback 机制设计规格书（GCC + Clang 双实现）

- 版本：**v1.6-final-r7（冻结版，change_1 落笔，2026-07-23）**
- 状态：终门禁四方评审 → 仲裁（VLA P0 采纳修复）→ **R6 定向验证全绿回填（2026-07-22：VLA 矩阵 48/48、记录格 4/4、Release 收尾 12/12、T16c 4/4、R4/R5 常驻回归零倒退）→ 终确认轮四方核销（Gemini/CL/Kimi GO，CX 编辑级 NO-GO 项全部落笔于本版）→ 冻结 → **change_1 落笔（R7 基线升级 + R0 显式化 + R7R 验收裁决回填,本版 = v1.6-final-r7）→ R7b 微修后 M1 开工**
- 实现基线：**R7 full patch** = `*-r5-full.patch` + `*-r5-to-r6.patch` + `*-r6-to-r7.patch` 依序叠加（或等价 r7-full；SHA-256 以 `codex-verification-r7-results-20260723/patches/SHA256SUMS` 为准）——R6 经审计与四方盲审修复 2 P0 + 2 P1 后的收敛态。R7 patch = 验证基线而非完整实现；M1/M4 新增面清单见 §8。
- 工具链：Tizen GCC 14.2.0 / Clang 21.1.1；环境：仅 GBS（armv7l/aarch64）
- 版本史：v0.1 设计 → V1-V7 验证 → 四方评审仲裁 → W1-W9（W4 证伪同名方案）→ v1.1 重命名重设计 → R3/R3-1R spike 双侧闭环 → v1.3 冻结 → 终审 NO-GO（P0 地址同一性）→ v1.4 + R4（R9，44/44）→ M0g 全量复核 NO-GO（丢失报告两 P0：linkonce 禁内联、RAUW 递归失效）→ v1.5 + R5 → 终门禁 NO-GO（VLA sizeof P0 + 工单同步事故）→ **v1.6 + R6（本版）**

---

## 1. 问题定义与事实基础

C99/C11 6.7.4（C23 6.7.5）：TU 内所有文件作用域声明均带 `inline` 且不带 `extern` 的函数定义为 inline definition，不产生外部定义；inliner 拒绝内联时调用点引用外部符号，`.so` 链接不报错，运行时 lazy binding 失败。GCC ≥5 与 Clang 语义一致，历史不出事仅因默认启发式恰好总内联。已证事故：A（ISF × GCC `-Os`）、B（libtpl-egl `src/tpl_utils.h:62` `tpl_getenv` × Clang MLGO → 整机黑屏；源码修复 diff 已产出，L5 独立走包流程）。任何改变内联决策的因素（-Os/MLGO/PGO/LTO/版本升级）均可随机引爆，防线必须对内联决策不敏感。

## 2. 目标与非目标

**G1 安全**：任何内联决策下不产生悬空 UND，且不得扰动任何既有符号的**导出性 / 绑定 / 地址同一性**（三轴分别对应 W4、灰窗、P0 三次实证缺陷）。**G2 一致**：双侧同一语义规则、同批测试。**G3 可审计**：兜底与退出全部入台账。**G4 可控**：opt-in，默认零偏离，仅经 GBS 注入。**G5 低维护**：改动限前端 linkage/判定层。
非目标：不改 C++ / gnu_inline / gnu89 语义；不替代 `-z defs` gate 与源码修复。

## 3. 设计

### 3.1 选项（两侧同名同义；C++ 模式三者均为静默 no-op，含不产生 unknown-warning-option 诊断）

| 选项 | 默认 | 作用 |
|---|---|---|
| `-fc99-inline-fallback` | off | 命中改写条件的候选生成重命名 hidden comdat 兜底定义（§3.4） |
| `-Wc99-inline-fallback` | off | 双模式告警（§3.6），可独立使用 |
| `-Wc99-inline-static` | off | R6+R7b 命名诊断；阶段 2 经 `-Werror=` 升级，包级 `-Wno-error=` 逃生 |

### 3.2 语义规则（单一事实来源，两层结构）

**分类层（自上而下首条命中）**：
R0 `main` → **显式排除**（GCC `MAIN_NAME_P (DECL_NAME (decl))` / Clang `FunctionDecl::isMain()`，叠加既有约束诊断，6.7.4p4：inline main 本身违规）。落地方式经 R7 修订：仅依赖既有诊断在 GCC 侧不成立（`warn_main` 只告警不剥 inline，main 会被改名致链接失败——盲审 F-02 实证）；显式检查为物理强制，语义不变。判据语义 = **hosted**：Clang `isMain()` 自含 `!Freestanding`；GCC 侧 M4 须配 `flag_hosted` 条件（`MAIN_NAME_P` 为纯名字匹配，freestanding 下双侧不对称记 §3.8④，GBS 为 hosted 平台、影响≈0）。
R1 gnu_inline 语义 → 不变。判据：GCC 前端既有翻转（`c-decl.cc:10531`）；**Clang 须显式检查 `GNUInlineAttr`（redecls 遍历）**——`extern __inline __attribute__((__gnu_inline__))`（glibc fortify 惯用）在 R5 前穿透 carve-out，已修（R5 fix3，`_FORTIFY_SOURCE` 真 header 集成用例零命中）。
R2 `-std=gnu89`/`-fgnu89-inline` → flag no-op；TU 内确有候选时一条 note。
R3 TU 内存在 `extern inline` 或 external linkage 非 inline **文件作用域**声明（先后均翻转）→ 不变（外部定义）。块作用域不参与（基线分歧见 §3.8）。
R4 `static inline` → 不变。
R5 其余 = C99 inline definition（定义实体，有函数体）→ 进入叠加层。

**R5 叠加层（非互斥，逐项适用；R8/R9 退出不解除 R6/R7 诊断义务——诊断的是源码债务，与是否兜底无关）**：
- **R8（属性退出）**：编译器**生效态**的 weak（GCC `DECL_WEAK` 覆盖 pragma 与被接受属性；Clang `WeakAttr` 含 pragma 落地，redecls+TU-final）/ alias / ifunc / used / constructor / section / 字面 visibility 属性（三取值均退出）→ 退出兜底、保持基线、专项 exclusion warning。`always_inline`/`noinline` 不在清单。GCC 拒绝 weak-on-inline（原生警告+丢弃）→ 生效态非 weak → 真 R5 照常兜底（正确），接受度分歧入 §3.8。
- **R9（取地址退出，P0 修复）**：本 TU 存在**产生运行期 use 的非调用引用**（真实取地址、初始化器/常量表达式引用）→ 该 TU 退出兜底，全部引用维持基线绑定外部符号（保地址同一性：6.2.2+6.5.9，6.7.4p6 的 unspecified 许可仅限调用）；专项 exclusion warning（address-taken 注记）。**按 C 语义属于不求值语境的引用不触发退出**（6.5.3.4p2：sizeof/typeof 操作数通常不求值，**但操作数为变长修饰（VM）类型时运行期求值、照常计入**——R6 修正：GCC 引用先暂存、于 `pop_maybe_used` 处按 `C_TYPE_VARIABLE_SIZE`/`c_type_variably_modified_p` 判据提交或丢弃，VLA 矩阵 48/48；未选中 `_Generic` 支、`?:` 常量假分支不求值不退出，16/16 回归；**保守过判（过退出）为允许行为**，具体双侧差异形态以 §3.8③ 记录格为准；Clang Sema 告警由 CodeGen 决策驱动，单一口径两处映射）。**判据边界**：覆盖前端可见引用；汇编名级引用（`alias("f")` 字符串、symver、内联 asm）不在其列——此类形态基线与兜底后均为响亮失败，行为不变。仅全 use 皆直接调用时执行 §3.4 改写。
- R6：函数体含可修改 static/thread 存储期对象 → `-Wc99-inline-static`（TU 末复核后发），阶段 2 error。
- R7a：引用 immutable internal linkage 标识符（static const、字符串字面量、internal 函数——警文注明传递状态风险）→ warning，**无论是否被 R8/R9 退出均照发**。
- R7b：引用 mutable internal linkage 对象 → 同 R6。

**叠加原因集合**：多条件同时命中时，exclusion 诊断按**规范固定顺序**并列全部原因（weak/visibility/alias/ifunc/used/constructor/section/address-taken——R5 实现既有顺序入文，台账可逐字节比对）；台账字段为原因集合。

### 3.3 兜底 linkage（D1 comdat；D1b **回退为 `linkonce_odr`**，R5 定案）

Clang：`LinkOnceODRLinkage`（复用 round1 V1 已验证的 `GVA_DiscardableODR` 现成映射通道）。R4 曾采用的 `linkonce` 非 ODR 属 interposable linkage，LLVM 内联器结构性拒绝内联（R4 产物实测 `-O2` 出线调用 vs 基线完全内联）——而非 ODR 的唯一动机（防 LTO 传播 divergent body）所防行为已是 §3.5 接受的偏离，纯成本零收益，回退。GCC：`make_decl_one_only` comdat。ELF 产物层同形（weak hidden comdat），R4 全部证据迁移有效。
**内联性保证（R5 实测锚定）**：兜底体与基线同等可内联——R5 parity 六组（真实源码，on/off × -O2/-Os）内联决策差异 **0**、`.text` 差值 **0**；全内联后产物 `.c99if` 符号数 = 0（N-K7 体积验收可达并已达）。

### 3.4 重命名兜底与改写机制

兜底符号 = `<原 assembler 名>.c99if`（拼写锁定：双汇编器/双链接器/binutils 全过、平台 2938 ELF 零碰撞）。comdat group key = 同一重命名字符串，**双侧逐字节一致**（共享常量，混链合并的前提，R4/R5 实测）。hidden visibility（pragma visibility 区域内亦强制 hidden；字面属性已并入 R8 退出）。
**威胁模型**：`.c99if` 后缀在 C 标识符层无碰撞；asm label 层可伪造，暴露面与 GCC clone 后缀（`.isra.N` 等）等同——同 TU 碰撞双侧响亮报错（实测）；跨 TU 蓄意伪造出威胁模型；缓解 = 平台碰撞扫描入 T21/阶段 1（首轮基线零命中）。
**改写域**：仅"全 use 皆直接调用"的 TU（R9）。改写不触碰原符号命名空间——正确库（含 glibc 模式）的导出、绑定、地址零扰动（G1 三轴）。
**Clang 改写时序（规范性 = R5/R6 实测机制的规范化描述；本段历史上连续两版催生实现错误，本版按已验证实现钉死）**：
```
候选按原名正常 emit（不预建任何重命名定义）；
CodeGenModule::Release() 中、全部用户与元数据产生完成后、visibility 等终结检查之前执行 finalizeC99InlineFallbacks：
  对每个候选检查原名 Function 的最终 IR uses（逐 Use 粒度；此时含递归/晚 deferred/晚取地址）：
    存在 ≥1 个真实直接调用且全部 **uses** 均为直呼被调操作数位（逐 Use 判定 `Call->isCallee(&U)`——同一调用中的参数位引用计为非调用 use，R7 修订：User 粒度旧读法正是 R6 P0 根因；retention 类元数据用户 llvm.used/llvm.compiler.used/llvm.global.annotations 豁免于计数）→ 原地 Fn->setName(<原名>.c99if) + linkonce_odr + hidden + comdat（原因：同一 Value 对象，全部 users 含递归自引用天然跟随，无 RAUW/删除/回滚）
    存在非调用 use → 不动（R9 退出），发 exclusion
  audit 告警于改名提交时发出；本步之后的任何收尾只允许引用重命名定义
```
断言支撑：自递归/互递归/晚 deferred 用户/晚取地址 8/8 + `__attribute__((annotate))`、`-fcoverage-mapping` 元数据收尾 12/12（R6，产物无原名残留引用）。`register_callback(&f)` 类不透明回调传参是真实地址 use，R9 本就退出，无需额外机制。GCC 侧 decl 级改名天然覆盖（`symtab->change_decl_assembler_name`，改名先于 comdat 化使 group key 取新名）。

### 3.5 明示语义偏离

divergent body 任选合并（含 LTO prevailing 统一与非 LTO 下 ODR 假设的 IPO 逐调用点折叠——均等价于 6.7.4p6 逐调用 unspecified 选择，受影响程序 patch 前本已损坏）；R7a 引用绑定 comdat 幸存 TU 的实例（传递状态风险警文注明）；符号级可观测性（.symtab 内 `.c99if` 可见，不入 .dynsym）；跨 DSO 兜底地址不唯一（同 DSO comdat 唯一）；interposition 失效。全部告警于 pre-LTO 发出并归因原始 TU。

### 3.6 warning 双模式（规范矩阵经 R4 60 格 + R5 unevaluated 扩展 76 格实测）

盘点（仅 `-W`）：TU 末，扫描集合 = 分类层 R5 全集，R8/R9 退出项带原因集合注记照常入盘点（它们是无保护残余风险）；GCC = 候选位 + `C_DECL_USED` 扫描；Clang = 由 CodeGen 决策结果驱动（fix4 后单口径）。审计（`-f`+`-W`）：仅对实际改写项，**改名提交时**告警；同开时审计抑制盘点，exclusion 照发不去重。unreferenced 任何模式不告警。诊断位置 = header 定义行（宏展开取 header 内展开点）。

### 3.7 GCC 侧机制要点

两段式：候选标记于 `start_function`/`pushdecl` 后（`DECL_LANG_FLAG_8`；FLAG_7 与 `C_DECL_UNDERSPECIFIED` 冲突）；终局改写于 `c_parse_final_cleanups`（`check_inline_statics` 之后、`finalize_compilation_unit` 之前），判据四条件：候选位 ∧ `DECL_EXTERNAL` 仍置位 ∧ `DECL_INITIAL` 非空 ∧ R9 通过。R9 判据 = 前端 TU 级引用计数（`build_external_ref` 全引用 + `build_function_call_vec` 直呼；sizeof/typeof 内引用暂存、`pop_maybe_used` 处按 VM 类型判据提交或丢弃——R6 机制；`TREE_ADDRESSABLE` 经 R4 证伪不可用）。改写五步：`change_decl_assembler_name` → 清 `DECL_EXTERNAL` → `make_decl_one_only` → hidden → `DECL_COMDAT=1`。**查询谓词零副作用**（`mark_address_taken` 仅在 apply 路径——纯 `-W` 模式产物与基线逐字节一致，R5 实测，阶段 1 安全承诺的物理保证）。PCH：GBS C 包实测使用率 0%（3541 条构建命令），flag×PCH 组合**响亮报错**（sorry/error，非静默丢候选位；**M1/M4 落地项**——R7 基线未实现，归属工单 PR-2/M4，勿以现在时理解为既有守卫）；阶段 1 复用 L1 通道核对平台包 PCH；M4 评估 decl lang-flag 位替代（可序列化）。

### 3.8 已知双侧基线差异档案（patch 不制造不修复，测试固化为"记录"）

①块作用域 `extern` 先于 inline 定义：GCC 产强定义 / Clang UND。②weak-on-inline 接受度：GCC 拒绝（→兜底）/ Clang 接受（→R8 退出）；该分歧经 R9 限于无地址语义场景。③"已求值但被丢弃"构造（`(void)f;`、`if(0){p=f;}` 后调用）：GCC 退出（保护面损失，UND 基线）/ Clang 改写（无地址物化，安全）——双向均安全，矩阵各含一条记录格冻结每侧期望（R6 4/4）。**条目④（R7 实测 4 格）：inline main 既有诊断差异**——Clang 前端硬错拒绝（不进任何后续路径）/ GCC `warn_main` pedwarn 放行；R7 双侧显式排除后 GCC 放行形态不再有改名风险（盲审 F-02 泄漏路径已封）；freestanding 判据不对称为已知边界（hosted 平台影响≈0，M4 补 `flag_hosted` 后闭合）。

## 4. 决策点终局

D1 comdat（重命名 hidden）；**D1b linkonce_odr（R5 回退定案，推翻 R3 轮错误裁决）**；D2 R6+R7b 阶段 2 error / R7a warning；D3 双模式；D4 Clang 先行；D5 命名核查闭环。全部关闭。

## 5. 测试矩阵（常驻回归资产）

地址交叉矩阵 44 格（含 P0 回归：R3+R5 `&f` 恒等）；告警矩阵 76 格（含 unevaluated 列）；Release 收尾四形态断言（递归/互递归/晚用户/晚取地址）+ annotate/coverage 元数据两组；R1 双变体 + `_FORTIFY_SOURCE` 集成；R8 全属性矩阵（GCC 直接 weak attribute 行为差异为已知记录非失败）；叠加原因三用例；divergent body（非 LTO/ThinLTO/full LTO）；parity 微基准（on/off 零差异 + `.text` 零差值 + 全内联 `.c99if`=0）；纯 `-W` 产物字节一致；T3 系可见性零污染（W4 回归）；T3b/T3c 声明顺序与块作用域；T9（取地址→退出）；T16 混链逐字节一致；T16c 归档跨界 comdat 去重 + 负向断言（bfd/LLD 对 `.c99if` 零 warning/error，R6 4/4）；VLA 引用矩阵 48 格 + 档案条目③记录格；T21 静态扫描（UND 求差 + `.c99if` 盘点，报告去后缀呈现）+ 碰撞扫描；C23/-O0 变体；C++ 三选项零诊断（含 `-Werror`）。

## 6. GBS 集成与灰度

阶段 1（仅 `-W` 盘点）：台账（含 R8/R9 注记与原因集合）+ L1 LTO 包清单 + parity 抽查；盲区（绕过全局 CFLAGS 的包）逐包标注。阶段 2（`-f` + `-Werror=c99-inline-static`）：镜像回归 T19（libtpl-egl × MLGO 真机出图）/T20（ISF × -Os）/T21。灰度纪律：禁止非 hidden comdat 中间形态；单侧/分批先行安全（patched 世界自包含）。逃生：包级 `-Wno-error=`。

## 7. 验证台账（历轮汇总）

| 轮 | 要点 | 状态 |
|---|---|---|
| R1(V1-V7) | Clang GVA 通道、GCC 版本与时序、双模式可行性、混链、LTO、事实核查、扫描原型 | 闭环 |
| R2(W1-W9) | **W4 证伪同名方案**（可见性污染）；挂点/属性/R7 频率/静态库/C23 定案 | 闭环 |
| R3+R3-1R | 双侧 spike GBS 实编译、a-i 全过、混链逐字节、真机运行+perf | 闭环 |
| R4 | R9 实现、地址矩阵 44/44、告警 60/60、weak 生效态、碰撞扫描、GBS RPM 双侧 | 闭环 |
| R5 | 六项修复 57/57：D1b 回退（parity 零差异）、Release 收尾机制、gnu_inline、判据统一（76 格）、原因集合、副作用分离+PCH 0% | 闭环 |
| R6 | VLA 判据修正（暂存+`pop_maybe_used` 提交，48/48）、记录格 4/4、Release 收尾+元数据 12/12、T16c 负向 4/4、R4/R5 常驻回归零倒退；RPM 操作包备妥（228 RPM 离线依赖 + 校验值 + dev 机脚本；depanneur worktree 问题经独立 clone 规避） | 闭环 |
| R7 | 基线审计（Claude 逐行 + 四方零上下文盲审）收敛 2 P0（Clang Use 粒度、GCC _Generic 去重）+ 2 P1（≥1 直呼前置、R0 main）→ 修复 + 定向 33/33 + 常驻矩阵零倒退；R7R 验收轮：修复本体发现方验收通过，K-R7R-1（前置闸告警）裁 A 方案回修，freestanding/PCH/碰撞诊断项归属 M1/M4 | **闭环；RPM 以 R7b patch 在 dev 机收口 = M1 硬前置** |

## 8. 里程碑与 M1/M4 新增面

M0（设计与验证）：除终门禁外全部完成。**终确认轮**（轻量：四方对照终门禁仲裁裁决表逐条核销 + CX 专项确认 VLA 修复 + 工单/spec 一致性对读；送达核对含工单版本一致性）→ 冻结 → M1。
**M1/M4 相对 R7 patch 的新增面清单**（工单同步，R6 patch 未含）：R6/R7b + `-Wc99-inline-static` 全套（注册/TU 末复核/mutable 检测）、R2 note、C++ 三选项静默正式化、lit/DejaGnu 测试套件化（§5 全量落地）、GBS packaging 正式集成（含 R6 RPM 收口）、spike 临时 flag 别名移除、GCC decl lang-flag 位评估（PCH）。
M2：阶段 1 盘点 + L1/L2；M3：阶段 2 + 镜像/真机回归（含 gdb 顺带项）；M4：GCC 正式实现（基线 **R7 GCC full patch** = r5-full + r5-to-r6 + r6-to-r7 依序叠加）；M5：`-z defs` gate 衔接。

## 附录：方法论教训台账（历轮沉淀）

①验证证据锚点精度（R1）；②模拟证据的证伪价值与效力边界（W4/DIS-4）；③改写引用类设计必须做改写域×未改写域交叉身份断言，三轴 = 导出/绑定/地址（P0）；④共识声明限于实测维度，送达核对为仲裁前置（M0g 双 P0 存活根因）；⑤关键横切测试（parity）不得逐轮推迟——本项目推迟三次的测试恰好压着一个 P0；⑥增量编辑出稿必须全文一致性走读（v1.4 编辑事故）；⑦规范文本连续催生同类实现错误时改用规范性伪代码（RAUW 段落）；⑧评审覆盖必须多家并集：R6 基线审计有效性矩阵实证——同一份 ~300 行代码，四位评审（含设计方）各有真实命中与漏判，四个实锤缺陷无任何单一评审者全覆盖，两个 P0 均为单家独中，"我审过"不构成放行依据；⑨"全对但漏判 + 放行"是最危险的评审失败模式：所写各条均正确却漏掉全部缺陷并给最宽松结论，以正确细节为宽松结论背书——对策：评审输出必须含攻击面覆盖声明，仲裁对"零发现 + 放行"类结论施加更强交叉复核。
