# design_changes/change_1.md — R7 基线升级与 R0 落地方式修订(提案,待开发者确认后由开发者执行)

## 背景
R6 基线经 Claude 逐行审计 + 多家零上下文盲审,收敛 2 个 P0(Clang Use 粒度直呼判定、GCC _Generic 去重漏计)与 2 个收敛 P1(GCC 缺引用前置、R0 main 未显式排除),R7 轮全部修复并验证:定向断言 33 PASS / 0 FAIL,常驻矩阵(VLA 48、语义 16、Release 12、地址 44、告警 76、T16c 4)零倒退,full 与 R6+incremental 树等价校验通过。

## 变更项(冻结文档的最小触点)
1. **实现基线行**(spec 头部、design.md §2.3、工单基线行):
   R6 → **R7 full patch**(= r5-full + r5-to-r6 + r6-to-r7 叠加,或等价 r7-full;SHA 见 codex-verification-r7-results-20260723/patches/SHA256SUMS)。
2. **spec §3.2 R0**:由"排除(维持现有约束诊断)"修订为"**显式排除**(GCC MAIN_NAME_P / Clang isMain(),叠加现有约束诊断)"——评审收敛结论:仅依赖既有诊断在 GCC 侧不成立(warn_main 仅告警不剥 inline,main 会被改名致链接失败)。
3. **spec §3.8 基线差异档案**:新增条目④,收录 R7 的 4 个 "inline main 规格冲突记录格"(双侧对 inline main 的既有诊断级别/行为差异,详情以 R7 ASSERTION_TABLES 对应格为准)。
4. **横评依赖包**:patches/ 目录替换为 R7 四层 patch(或 r7-full 两件),_MANIFEST 与 SHA256SUMS 同步重生成;工单出口判据中的"R6 常驻回归"表述改"R7 常驻回归"(矩阵内容不变,仅基线标注)。

## 不变项声明
机制规则(R1–R9)、接口契约、诊断契约、命名律均无变化——本变更为缺陷修复级基线升级 + 一处落地方式从隐式改显式,不触发设计重开评审;但按 R1 纪律仍以本 change note 留痕,由开发者本人执行文档修改并升版本号(建议 spec 标注 v1.6-final-r7、design.md v1.0.1)。
