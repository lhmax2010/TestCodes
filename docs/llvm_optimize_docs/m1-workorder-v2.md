# M1 实现工单 v2：`-fc99-inline-fallback` Clang 正式 patch（全文重写版，给 Codex）

- 依据：**《c99-inline-fallback-spec-v1.6-final-r7.md》为唯一设计依据**（终确认轮通过冻结后生效）。**本工单与 spec 冲突时，以 spec 为准并立即报告冲突，不得按工单执行冲突项。**
- 基线代码：**R7b full patch**（Clang = `clang-c99-inline-fallback-r7b-full.patch`，与 r7-full 逐字节相同；GCC = `gcc-c99-inline-fallback-r7b-full.patch` = R7 + r7-to-r7b 增量，K-R7R-1 方案 A 修复后的收敛终态，发现方验收 GO）。断言基础：R7 定向 33/33 + 常驻矩阵全绿（VLA 48、告警 76、地址 44、Release 12、parity 零差异）。本工单 = R7 patch → 生产级 patch 的工程化，不是重新设计。
- M1 启动硬前置：①终确认 GO 且 v1.6 冻结；②R7b patch 的双侧 GBS RPM 在 dev 机收口（操作包与脚本已备妥：`run-manual-gbs-build.sh`）。

## PR-1 codegen 核心（R6 机制工程化）
1. 选项正式化：`-fc99-inline-fallback` 注册；C/C++ 均接受、C++ 静默 no-op（三选项均含不产生 unknown-warning-option 诊断）；spike 临时 flag 别名移除。
2. 分类：spec §3.2 两层结构逐条——R0 main 排除；**R1 显式 `GNUInlineAttr` redecls 检查**（复用判定链不够，glibc fortify 形态靠此排除）；R2 note；R3 文件作用域；R8 生效态判据（WeakAttr 含 pragma 路径 redecls+TU-final / alias / ifunc / used / constructor / section / 字面 visibility 三取值）；**R9 = Release 末按最终 IR users 判定**（全部为直接调用才改写），exclusion 原因按规范固定顺序集合并列。
3. 改写机制 = **spec §3.4 规范块**：候选按原名正常 emit；`Release()` 中、全部用户与元数据产生完成后、visibility 等终结检查之前执行 `finalizeC99InlineFallbacks` 原地 `setName(<原名>.c99if)` + **`LinkOnceODRLinkage`** + hidden + 显式 `getOrInsertComdat(<新名>)`+`setComdat`；无 RAUW、无预建、无回滚；audit 告警于改名提交时。
4. 出口判据：R7 全套常驻回归（地址 44 + VLA 48 + 告警 76 + Release 收尾/元数据 12 + 记录格 + T16c 负向 + parity 零差异 + 纯 `-W` 字节一致）重跑全过；体积断言（全内联→`.c99if`=0，R5 已证可达）。

## PR-2 诊断
1. `-Wc99-inline-fallback` 双模式：盘点 = 分类层 R5 全集含 R8/R9 退出项带原因注记，**由 CodeGen 决策驱动**（非 Sema 独立扫描）；审计 = 改名提交时；同开审计抑制盘点、exclusion 不去重；诊断位置 = header 定义行。
2. **VM-sizeof 角落台账对齐（CL-N5-3）**：GCC 因 VM-sizeof 引用退出时须发 exclusion 入台账（对齐 Clang），补双侧断言。
3. `-Wc99-inline-static`（R7 patch 未含，本 PR 新增）：R6+R7b 合并组，**TU 末复核后发**（防 T3b 误杀）；R7a warning 退出后照发；`-Werror=`/`-Wno-error=` 升降测试固化。
4. flag×PCH = 响亮报错（sorry/error）。
5. 出口：告警 76 格 + 叠加原因规范序断言全绿。

## PR-3 lit 测试套件：spec §5 常驻资产全量落地（含 P0 地址恒等、VLA 行、记录格、annotate/coverage、`_FORTIFY_SOURCE` 集成、C23/-O0、C++ 零诊断）。
## PR-4 GBS 集成：patch 入 llvm 包 packaging（勿触碰 MLGO 项目既有 dirty 文件）；双架构构建；**R7 全套常驻断言在 RPM 编译器上重跑**（非冒烟）；`--help` 双确认。

## 纪律
每 PR 附 diff + 测试输出 + spec 条目映射表；Claude 评审只认 diff → 异构评审 gate → 合入；发现冲突：停、报、以 spec 为准。M4（GCC）基线 = **R7 GCC full patch**，同模板另发，新增面同 PR-2（c.opt 选项位 + `check_inline_statics` 实施点）+ 新发现 weak 分歧点即报告义务。
