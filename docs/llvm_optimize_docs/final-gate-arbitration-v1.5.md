# 终门禁仲裁报告（v1.5 → NO-GO → v1.6 修订 + R6 定向验证）

- 日期：2026-07-22。送达核对：应收 4 / 实收 4（Gemini GO-w-c、CX **NO-GO**、Claude-workspace GO-w-c、Kimi GO-w-c；Kimi 报文有字符重复损坏但内容完整可还原）。
- **仲裁结论：NO-GO 成立（CX-N4-1 VLA P0 + 工单事故）。执行 v1.6 修订 + R6 定向验证 → 终确认 → 冻结。**
- 共识面（本轮不再重开）：三个旧 P0 的修复获 CL/Kimi 双侧编译器独立复测确认；D1b 回退、gnu_inline、叠加原因、副作用分离、RPM 重定性获四方认可；R9 统一判据的**方向**四方认可，缺陷在 GCC 守卫粒度。

## 裁决表

| 问题 | 裁决 | 落实 |
|---|---|---|
| **CX-N4-1（P0）VLA sizeof 运行期求值逃逸地址**（`sizeof(int[consume(f)])` → GCC 产 `.word f.c99if`，与 R3 TU 组合双地址；Clang 天然正确） | 采纳 | R9 判据定义修正为"**按 C 语义（6.5.3.4p2）unevaluated** 的语境不触发退出"——VLA sizeof/`typeof`(VM 类型) 属求值语境；GCC 守卫增加 variably-modified 类型检查（操作数 VM → 照常计数 → 退出）。R6 验证 + 地址矩阵增 VLA 行 |
| **CX-N4-2=CL-N4-2=K-N4-1（P1）A6'' 五处 v1.4 残稿**（LinkOnceAny/旧 RAUW 时点/Sema 盘点/60 格/R3-1R 基线 + 8 字节残留过期任务） | 采纳，**设计方第三次增量编辑事故自认** | 工单全文重写（教训⑥扩展适用于全部配套件）；增"冲突以 spec 为准并报告"条款；"工单↔spec 版本一致性"入终门禁送达核对清单（Kimi C1） |
| **CX-N4-3=CL-N4-1=K-N4-2（P1）§3.4 伪代码 ≠ 已验证机制** | 采纳，按 CL 复测结论取实测机制（原地 `setName` 改名，无 RAUW/回滚，结构性免疫递归——优于伪代码方案） | §3.4 重写：原名正常 emit → Release **最后一步** `finalizeC99InlineFallbacks` 对全直呼候选原地改名+linkonce_odr/hidden/comdat，否则不动；audit 告警时点 = 改名提交时；后序收尾只允许引用重命名定义。§5"RAUW 四形态"更名"Release 收尾四形态"（CL-N4-5）；增 `__attribute__((annotate))` 与 `-fcoverage-mapping` 两组 lit 断言（K-N4-2） |
| CL-N4-3=CX-N4-4（(void)f / if(0) / (void)&f 双侧分歧，双向均安全） | 采纳 CL 方案 A | §3.8 档案条目三 + 矩阵 2 条"记录"格（每侧期望值显式冻结，满足 CX 共享测试预期要求）；不改编译器 |
| Kimi C3/K-N4-4（PCH 语义两读） | 采纳 | flag×PCH = **响亮报错**（sorry/error），非静默丢位；阶段 1 复用 L1 通道核对平台包 PCH |
| Kimi C4/K-N4-5（原因集合顺序） | 采纳 | R5 实现的固定顺序（weak/visibility/alias/ifunc/used/constructor/section/address-taken）写为规范序，台账可逐字节比对 |
| K-N4-3（汇编名级引用划界） | 采纳 | §3.2 R9 补句：前端可见引用为限；alias 字符串/symver/内联 asm 形态基线与兜底后均响亮失败，行为不变 |
| Gemini GCA-N4-1（伪代码地位） | 被 P1 重写吸收 | 重写后即"实测机制的规范化描述"，地位唯一 |
| Gemini GCA-N4-2（不透明回调注册） | 部分采纳 | `register_callback(&f)` 是真实地址 use，R9 本就退出——§3.4 补一句澄清；手动豁免属性建议**驳回**（新增属性面违反 G5，且无实证需求） |
| Gemini 就绪性 1（T16c 负向断言：链接器对 `.c99if` 零 warning/error） | 采纳 | 入矩阵 |
| Gemini 就绪性 2（weak 生效态双侧"各随基线"的 G2 张力） | 部分采纳 | 差异点已由 §3.8 条目二穷举（weak-on-inline 唯一分歧源）；不做统一规则（改基线超范围），工单增"新发现 weak 分歧点即报告"义务 |
| CX-N4-5（§10 空引用） | 采纳 | 文本修正 |
| CX RPM 条件 | 采纳 | RPM 以 **R6 修复后 patch** 构建（非 R5 hash），仍为 M1 硬前置 |

## R6 定向验证 prompt（发 Codex，单任务）

```
【背景】终门禁发现 P0：R5 给 GCC 的 in_sizeof/in_typeof blanket 守卫把 VLA
sizeof（C11 6.5.3.4p2：操作数为 VLA 类型时 sizeof 运行期求值）也当作
unevaluated 放行，实测 sizeof(int[consume(f)]) 产出 .word f.c99if 逃逸兜底
地址（Clang 因 IR users 判据天然正确退出）。R9 判据定义已修正为"按 C 语义
unevaluated 的语境不触发退出"。同批落实：§3.4 伪代码已按 R5 实际机制
（Release 最后一步原地 setName 改名）重写；两个双向安全分歧构造入档案。

【任务 1：GCC 守卫修正】in_sizeof/in_typeof 守卫增加 variably-modified 类型
检查（操作数 VM → 照常计入引用计数 → R9 退出）。实现说明选用的判定 API
（c_vla_type_p / C_TYPE_VARIABLY_MODIFIED 等）与检查时点。

【任务 2：VLA 地址矩阵】新增行 × 双编译器 × O0/O2/Os × 非 LTO/LTO：
a. sizeof(int[consume(f)])（CX 复现源码）→ 双侧退出、无 .c99if、地址（如
   逃逸）绑定外部 f；与 R3 TU 交叉链接后 &f 恒等；
b. typeof(int[consume(f)]) 变体同断言；
c. 固定大小 sizeof(&f)/typeof(f) 回归（仍不退出、照常兜底——确认修正
   未过宽）；
d. _Generic 五形态 + ?: 常量假分支 16 格回归零倒退。

【任务 3：档案记录格】(void)f;+调用、if(0){p=f;}+调用 两构造 × 双侧：
按 §3.8 条目三冻结的每侧期望值断言（GCC 退出/UND、Clang 改写/.c99if），
入矩阵为"记录"格。

【任务 4：Release 收尾断言】按重写后 §3.4 机制复跑四形态 8 格（更名
Release 收尾断言）+ 新增两组：__attribute__((annotate)) + 候选、
-fcoverage-mapping + 候选（验证改名后元数据收尾引用一致、无原名复活）。

【任务 5：T16c 负向断言】混链场景链接器（bfd/LLD）对 .c99if 符号零
warning/error。

【任务 6：GBS RPM 收口准备】以 R6 修复后 full patch 重新导出源码/哈希/
依赖包，产出 dev 机手工 gbs build 的完整命令序列（armv7l+aarch64），
不在沙箱内执行特权步骤。

【交付】GCC 增量 diff + 任务 2-5 断言表 + R5 全套常驻回归零倒退确认 +
任务 6 操作包。
```

## 流程

R6 回填 → v1.6（spec 修订 + **工单全文重写**）→ **终确认轮**（轻量：四方对照本报告裁决表逐条核销 + CX 专项确认 VLA 修复 + 工单/spec 一致性对读；非全量重审——本轮四方对设计主体的共识已达成，剩余全部为已定裁决的落实验收）→ 冻结 → M1（RPM 以 R6 patch 在 dev 机收口为硬前置）。若终确认再出实质缺陷则回全量流程。
