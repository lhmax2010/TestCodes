# change_1 落笔包(复制粘贴即用;执行后 spec 升 v1.6-final-r7、design.md 升 v1.0.1、本包与 change_1 提案归档 docs/design_changes/)

## 一、变更 1:三处基线行(查找→替换)

【spec 头部"实现基线"行】替换为:
- 实现基线:**R7 full patch** = `*-r5-full.patch` + `*-r5-to-r6.patch` + `*-r6-to-r7.patch` 依序叠加(或等价 r7-full;SHA-256 以 `codex-verification-r7-results-20260723/patches/SHA256SUMS` 为准)——R6 经审计与四方盲审修复 2 P0 + 2 P1 后的收敛态。R7 patch = 验证基线而非完整实现;M1/M4 新增面清单见 §8。

【design.md §2.3 末句】替换为:
基线代码 = **R7 full patch**(r5-full + r5-to-r6 + r6-to-r7 叠加;审计与盲审收敛,SHA 见 R7 结果目录)。

【工单基线行】"R6 full patch(…)"替换为:
**R7 full patch**(`clang/gcc-c99-inline-fallback-r7-full.patch`,或 R6 + `*-r6-to-r7.patch` 增量;断言基础:R7 定向 33/33 + 常驻矩阵全绿)。本工单 = R7 patch → 生产级 patch 的工程化。
同时全文将"R6 常驻回归"字样改为"R7 常驻回归"(矩阵内容不变)。

## 二、变更 2:spec §3.2 R0 行替换为:

R0 `main` | **显式排除**:GCC `MAIN_NAME_P (DECL_NAME (decl))`、Clang `FunctionDecl::isMain()`,叠加既有约束诊断(C99 6.7.4p4 / C23 6.7.5:inline main 本身违规)| 落地方式经 R7 修订:仅依赖既有诊断在 GCC 侧不成立(`warn_main` 只告警不剥 inline,main 会被改名致链接失败——盲审 F-02 实证);显式检查为物理强制,语义不变

## 三、附录 A 追加两条(接在现有⑦之后):

⑧ 评审覆盖必须多家并集:R6 基线审计的有效性矩阵实证——同一份 ~300 行代码,四位评审(含设计方)各有真实命中与漏判,四个实锤缺陷无任何单一评审者全覆盖,两个 P0 均为单家独中;"我审过"不构成放行依据,异构盲审并集才是。
⑨ "全对但漏判 + 放行"是最危险的评审失败模式:某评审所写各条均正确,却漏掉全部四个缺陷并给出最宽松结论——比误报危害更大,因为它以正确细节为宽松结论背书。对策:评审输出必须包含攻击面覆盖声明,仲裁对"零发现 + 放行"类结论施加更强的交叉复核。

## 四、变更 4:发 Codex 的重打包 prompt

```
任务:横评依赖包基线升级重打(R6→R7)。在既有 design-dependencies 打包流程上仅改组 3 与联动件:
1. patches/ 替换为 R7 集:四个历史 patch 保留 + 新增 clang/gcc-c99-inline-fallback-r6-to-r7.patch 与 r7-full 两件(共 8 件,_MANIFEST 注明"应用顺序 r5-full→r5-to-r6→r6-to-r7,或直接 r7-full");每件 SHA 与 codex-verification-r7-results-20260723/patches/SHA256SUMS 对账,r7-full 与增量叠加做树等价校验;
2. 组 1 文档以开发者落笔后的 v1.6-final-r7 spec 与更新版工单为准(内容指纹:grep -c "R7 full patch" ≥1 且 "R6 full patch" =0;沿用 SHA 判据纪律,不用 mtime);
3. verification/ 追加 R7 REPORT + ASSERTION_TABLES 及新增用例(f(0,f)、_Generic 取地址、inline main 正反、R3 三序),CASES_INDEX 同步;
4. 重生成 SHA256SUMS、_MANIFEST(核验命令实际输出粘贴)、顶层 tar 哈希;组 5 payload 不变可复用。
主源码树保持 clean;产出打包报告(各组核验逐项列出)。
```

## 五、变更 3:挂起待料
inline main 4 个记录格内容发 Claude 核验后,再落 §3.8 条目④(定稿文本届时由 Claude 提供)。

## 六、落笔终态指纹(2026-07-23 对账通过,评审清点以此为准)

| 文件 | SHA-256 |
|---|---|
| c99-inline-fallback-spec-v1.6-final-r7.md | `80f9d564f1a2aa4e29aed15057e08c23f7e7f89cb59931aa589825a006f4d131` |
| m1-workorder-v2.md | `c17ebcf2631394116bfad8949de1909298850cff116ba65e0e0db6a34a0f9045` |

- 对账记录:开发者目录(llvm_optimize_docs/)与仲裁侧交付件逐字节一致,双侧独立 sha256sum 输出相同。
- 本表为 change_1 落笔后的文档终态官方指纹;后续任何评审材料清点、打包组 1 门禁,一律以本表哈希对账,不使用 mtime、不凭记忆书写内容串(R7R 轮"伪指纹自查命令"事故的纠正措施)。
- 附注:上述 spec 哈希已含 R7R 验收裁决回填(§3.4 Use 粒度、§8 M4 基线 R7、R0 hosted 注、§3.8④、PCH 改标、台账 R7 行);工单哈希已含依据行切 -r7 与 PR-2/PR-4/M4 归属增补。R7b 微修为纯代码轮,不动这两份文档;若未来任何轮次触碰文档,须重新对账并在本表追加新行(旧行保留作版本史)。

### 指纹表追加(2026-07-23,R7b 验收 GO 后基线行小改)
| m1-workorder-v2.md(基线行 R7→R7b) | `e27a5d32690876550fed24c644a39c43bd2530127535c8a1dfb05e87265ece11` |

旧行保留作版本史;spec 哈希不变(R7b 属纯代码轮,方案 A 无 spec 文本修订——Kimi 验收自洽确认)。
