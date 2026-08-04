# 项目设计文档 — C99 Header Inline Fallback（GCC + Clang 双实现）

## 0. 元信息
- 版本：v1.0.1（内容基线 = spec v1.6-final-r7；change_1 落笔 2026-07-23）
- 创建时间：2026-07-22
- 状态：**Frozen**
- 冻结依据：本设计未走模板默认的"三方一轮评审"，而是经过更强流程——6 轮机器验证（R1–R6，真实 GCC 14.2.0/Clang 21.1.1 spike 编译器 + GBS RPM + rpi4 真机）、4 轮全量四方评审 + 5 轮终确认（ChatGPT/Codex、Kimi、Gemini、Claude-workspace），48+ 项问题零残留，3 个 P0 在实现前被产物级证据击落。四方终审全 GO 记录与仲裁报告存于 `llvm_optimize_docs/`。
- **规范性附件（与本文档同为冻结基线，技术细节以附件为准）**：
  - A. `c99-inline-fallback-spec-v1.6-final.md` —— 完整技术规格（语义规则/机制/判据/偏离/测试矩阵）
  - B. `m1-workorder-v2.md` —— M1 实现工单（Phase↔PR 映射源）
  - C. `freeze-scan-log.txt`、`final-gate-arbitration-v1.5.md` 等历轮证据链
- 冻结铁律：开发期间任何人和 AI 不得直接修改本文档及附件 A/B；变更走 R1 流程（`docs/design_changes/change_N.md` 提案 → 开发者确认 → 开发者本人改并升版本）。**工单/代码与 spec 冲突时，以 spec 为准并立即报告冲突。**

## 1. 需求理解
### 1.1 核心目标
消除 C99 header plain inline（inline definition 无 `extern inline` 落地）在 inliner 拒绝内联时产生的运行时 undefined symbol 故障（已证事故：ISF × GCC `-Os`；libtpl-egl `tpl_getenv` × Clang MLGO → 整机黑屏），使平台对任何内联决策变化（MLGO/PGO/LTO/-Os/版本升级）免疫。
### 1.2 用户与场景
Tizen 平台工具链（GBS 构建，armv7l/aarch64）；受益方为全平台 C 包与 MLGO 等优化项目。
### 1.3 范围
In：Clang 21.1.1 正式 patch（M1，本文档 Phase 1–4）；GCC 14.2.0 正式 patch（M4，Phase 5，工单后续按同模板派生）；配套诊断/测试/GBS 集成。Out：C++/gnu_inline/gnu89 语义、`-z defs` gate（独立立项 M5）、源码修复 L5（独立包流程）。
### 1.4 假设与未决问题
无 `[ASSUMPTION]`（全部假设已在 6 轮验证中转为实测结论）。`[OPEN]`：无（终确认第五轮清零）。

## 2. 技术栈与约束
- 2.1 C++（LLVM/Clang 21.1.1 前端 + GCC 14.2.0 C 前端）；lit / DejaGnu 测试框架。
- 2.2 部署：仅 Tizen GBS（cross-armv7l / cross-aarch64 工具链包）；patch 经 packaging 序列入包。**注意：主 llvm/packaging 现有 MLGO 项目 dirty 文件不得混入提交。**
- 2.3 关键依赖：无新增第三方依赖（R8 天然满足）。基线代码 = **R7 full patch**（r5-full + r5-to-r6 + r6-to-r7 叠加；审计与四方盲审收敛，SHA 见 R7 结果目录）。

## 3. 架构设计
### 3.1 机制概述
opt-in flag 下，命中判定的 C99 inline definition 生成**重命名 hidden comdat 兜底定义**（`<符号名>.c99if`，linkonce_odr），本 TU 直接调用绑定本地拷贝；不触碰原符号命名空间（导出/绑定/地址同一性三轴零扰动）。
### 3.2 模块划分（详见附件 A §3–§5）
Clang：分类层（ASTContext GVA 分支 + R0–R9 判定）→ 改写层（`Release()` 收尾 `finalizeC99InlineFallbacks`，原地 `setName`）→ 诊断层（双模式 + `-Wc99-inline-static`）。GCC：两段式（`start_function` 候选标记 `DECL_LANG_FLAG_8` → `c_parse_final_cleanups` 终局改写五步）+ 前端引用计数 R9 判据（VM 类型经 `pop_maybe_used` 提交）。
### 3.3 数据流
源码 → 分类（R0–R5 首条命中 + R5 叠加层 R8/R9 退出、R6/R7 诊断）→ 改写或退出 → 产物（`.c99if` hidden comdat）+ 台账（原因集合，规范序）。
### 3.4 数据模型
无持久化数据；台账 schema = 包 × 函数 × 原因集合（附件 A §3.6）。

## 4. 接口契约（冻结，开发阶段不得修改）
- 4.1 选项：`-fc99-inline-fallback` / `-Wc99-inline-fallback`（双模式）/ `-Wc99-inline-static`；三者 C++ 模式静默 no-op（含不产生 unknown-warning-option）。
- 4.2 符号契约：兜底名 = `<原 assembler 名>.c99if`；comdat group key = 同一字符串，**双侧逐字节一致**（共享常量）；hidden visibility；linkage = linkonce_odr（Clang）/ one_only comdat（GCC）。
- 4.3 诊断契约：exclusion 原因集合按规范固定序（weak/visibility/alias/ifunc/used/constructor/section/address-taken）；诊断位置 = header 定义行；audit = 改名提交时；盘点 = 分类层 R5 全集含退出项。
- 4.4 语义规则表（附件 A §3.2）与偏离清单（§3.5）、基线差异档案（§3.8）整体属本契约。

## 5. 非功能性需求
- 5.1 性能：内联 parity 零差异 + `.text` 零差值（R5 实测锚定，Phase 回归必测）；全内联后 `.c99if` 符号数 = 0。
- 5.2 安全：patch 不引入 secret；`.c99if` 威胁模型见附件 A §3.4（平台碰撞扫描入 T21）。
- 5.3 可观测：台账 + T21 静态扫描（UND 求差 + `.c99if` 盘点）+ 碰撞扫描。
- 5.4 降级：包级 `-Wno-error=c99-inline-static` 逃生；纯 `-W` 模式产物与基线逐字节一致（阶段 1 安全承诺）。

## 6. 风险评估
| 风险 | 影响 | 概率 | 缓解 |
|---|---|---|---|
| spike→生产工程化引入行为偏差 | P0 复活 | 低 | 每 Phase 重跑 R7 常驻断言全集（44+76+48 格等）；manifest 纪律（diff+测试输出+文件哈希，评审只认文件系统实况） |
| GBS 构建环境差异 | 阶段延误 | 中 | R6 RPM dev 机收口为 Phase 1 硬前置；`run-manual-gbs-build.sh` 已备 |
| 文本/工单漂移 | 实现分歧 | 低 | "以 spec 为准并报告"条款 + 机械扫描四类模式清查随每 Phase 执行 |

## 7. 开发阶段拆分（DAG：P1→P2→P3→P4；P5 依赖 P1–P4 完成）
（各 Phase 范围/断言细节以附件 B 对应 PR 章节为准；此处为 SOP 骨架）

### Phase 1: codegen 核心（= 工单 PR-1）
- 目标：R6 patch 的 codegen 路径工程化（选项正式化、R0–R9 分类、Release 收尾改写、VM-sizeof 台账对齐）。依赖：无。预估 ~400 行（含测试）。
- DoD：工单 PR-1 出口判据（R7 常驻回归全过 + 体积断言）+ 模板 R3 五交付物 + R13 命令记录 + PR `[Phase 1]` + Review 闭环（R14）。
- **Phase 1 额外前置（强制）**：R10 PR 能力预检 + R12 现有项目扫描 + R1 启动前设计 Review（`docs/review/design_review_phase_1.md`，通读本文档与附件 A/B）+ **R6 RPM dev 机收口确认**。

### Phase 2: 诊断三件套（= 工单 PR-2）
依赖 P1。双模式告警、`-Wc99-inline-static`（TU 末复核）、VM-sizeof 台账对齐、PCH 响亮报错。出口：告警 76 格 + 叠加原因规范序断言。~350 行。

### Phase 3: lit 测试套件（= 工单 PR-3）
依赖 P2。附件 A §5 常驻资产全量落地。~600 行。

### Phase 4: GBS 集成（= 工单 PR-4）
依赖 P3。packaging 入包、双架构构建、**R6 全套常驻断言在 RPM 编译器上重跑**、`--help` 双确认。~150 行。

### Phase 5: GCC 侧（= M4，工单按本模板另行派生）
依赖 P1–P4 合入。基线 R6 GCC full patch；新增面：c.opt 选项位、`check_inline_statics` 实施点、DejaGnu、weak 分歧点报告义务。

## 8. 全局开发规约
R1–R14 以《1-设计文档生成工具.md》原文全文纳入为主干。**本项目增补规约（P 系列，与 R 系列同等效力）**：
- P1 manifest 纪律：每 Phase 交付 = diff + 实际测试输出 + 文件清单哈希；评审与仲裁只认文件系统实况（mtime/grep 可验），"声明已交付"不作数。
- P2 spec 优先：任何工单/代码与附件 A 冲突 → 停、报、以 spec 为准（对应 R1/R2 暂停项）。
- P3 异构评审：每 Phase 的 Review AI 为非实现方模型；`[BLOCKER]`/`[MAJOR]` 闭环后才可合并（R14 强化）。
- P4 机械扫描：每 Phase 收口跑四类残留扫描（基线标注/章节错引/挂点旧措辞/测试编号一致性），日志归档。
- P5 常驻回归不可裁剪：附件 A §5 矩阵为最小集，任何 Phase 不得以"与本阶段无关"为由跳过。

## 9. 目录结构约定
按模板默认结构（`docs/design.md`、`design_changes/`、`dev_memory/`、`checkpoints.md`、`review/`、`spinoffs/`），另加：`llvm_optimize_docs/` 存放附件 A/B/C 证据链（只读，等同 Frozen）。
