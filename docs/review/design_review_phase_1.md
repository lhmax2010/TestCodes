# Phase 1 启动前设计 Review

结论：带两项执行冲突记录后 GO，代码实现以 spec §3.2/§3.4/§3.6 为唯一
技术真相。

## 通读范围

已逐段通读 `docs/design.md`、附件 A
`c99-inline-fallback-spec-v1.6-final.md` 和附件 B
`m1-workorder-v2.md`，并交叉阅读终门禁仲裁、CASES_INDEX 和 R5→R7b
patch。

## Phase 1 必守映射

- R0 hosted `main` 排除；Clang 使用 `FunctionDecl::isMain()`。
- R1 显式遍历所有 redecl 的 `GNUInlineAttr`。
- R2 GNU89/`-fgnu89-inline` 整体 no-op；确有候选只发一条 note。
- R3 只认文件作用域声明关系；块作用域 extern 不得改变候选性。
- R4 static inline 不变。
- R5 由 ASTContext 的 `GVA_AvailableExternally` 作为 authoritative gate。
- R8 原因固定顺序：
  weak/visibility/alias/ifunc/used/constructor/section。
- R9 必须在 `CodeGenModule::Release()` 尾端按最终 IR 的每个 `Use` 判断；
  `CallBase::isCallee(&U)` 才是直呼，retention 元数据单独豁免，且必须至少
  存在一处真实直呼。
- 成功改写只能在同一 `llvm::Function` 上原地 `setName`，随后
  `LinkOnceODRLinkage`、hidden、同名 COMDAT；禁止 RAUW/预建/回滚。
- 兜底名碰撞必须响亮失败。
- 全内联或未引用函数不得留下 `.c99if`，保证体积不回退。
- C++ 三选项必须均可接受且静默 no-op；Phase 1 先落 `-f`，两个 `-W`
  在 Phase 2 完成。

## 发现

1. Prompt 指定 R6 开发起点，而 design 元信息与附件 A/B 叙述为 R7/R7b
   实现基线。按评测覆盖条款采用“R6 基线 + Phase 内引入 R7 修复”，详见
   conflict log。
2. `CASES_INDEX.md` 除 Prompt 明确排除的 T19/T20 外，还诚实标出 T3c、
   C23、C++ 三选项三个缺失资产。Phase 3 必须补建，不能把历史 runner
   误称为全量。
3. 历史 runner 绑定原作者绝对路径、ARM sysroot 与已不存在的 build
   目录；本次必须提供当前 workspace 可执行的 runner，并把原始历史 runner
   仅当作断言设计参考。

