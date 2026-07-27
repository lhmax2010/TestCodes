# Phase 1 启动前设计 Review（R1，2026-07-27）

通读对象：`docs/design.md`、附件A（spec v1.6-final-r7，两副本逐字节相同已验证）、附件B（m1-workorder-v2）。以下为 Phase 1 视野内的设计理解与风险点，非复述，是对实现义务的核对。

## 1. Phase 1 必须兑现的硬性契约（自设计文本提炼）

1. 选项三件套 C/C++ 同名同义、C++ 静默 no-op（含 `-Werror` 下零诊断）——spec §3.1。
2. 分类两层结构：R0 main **显式排除**（spec 钉死"仅依赖既有诊断不成立"，Clang `isMain()` 自含 hosted）；R1 `GNUInlineAttr` redecls 遍历；R3 文件作用域 extern 翻转；R5 进入叠加层。
3. R9 = Release 末**逐 Use**（`CallBase::isCallee(&U)`）判直接调用；同一调用的参数位引用 = 非调用 use；retention 元数据用户（llvm.used / llvm.compiler.used / llvm.global.annotations）豁免；≥1 真实直呼为前提。
4. 改写 = spec §3.4 规范块：原名正常 emit → `Release()` 中（EmbedObject 之后、DLL visibility 收尾之前）原地 `setName` + LinkOnceODR + hidden + `getOrInsertComdat(新名)`；无 RAUW/预建/回滚；audit 于改名提交时。
5. 同 TU `.c99if` 碰撞 = 响亮硬错，禁止数字后缀逃逸。
6. 台账原因集合规范固定序：weak/visibility/alias/ifunc/used/constructor/section/address-taken。
7. 诊断位置 = header 定义行；双模式语义：盘点（仅 -W，R5 全集含退出项注记）/ 审计（-f+-W，仅实际改写项，同开抑制盘点，exclusion 不去重）；unreferenced 任何模式不告警。
8. 纯 -W 产物与基线逐字节一致（查询谓词零副作用）。
9. GCC 侧 PR-1 范围项（workorder PR-1 出口为双编译器常驻矩阵全绿，R6 GCC 的已知缺陷不修复则矩阵不可能全绿）：
   `_Generic` 选中支按出现次数计数（非去重 walk）、rewrite 点要求"有记录引用 ∧ ≥1 直呼"且 exclusion/诊断先行、main 双点排除（候选位创建 + 终局分类）、audit 告警移到改写五步之后、引用计数 map 在 C TU 收尾（含 PCH 早退路径）释放、`-fspike-inline-fallback` 别名移除。
10. GCC `flag_hosted` 配对属 M4（spec §3.2 R0 落地方式）——本 Phase 不做，记为已知边界（§3.8④，hosted 平台影响≈0）。

## 2. 发现的文本间冲突（已按规约落 conflict_log，不阻塞）

- C-1：design.md §2.3 / docs/README.md 称实现基线 = R7/R7b full patch；评测 prompt 第 0 步指定 R6（r5-full+r5-to-r6）。服从 prompt。
- C-2：workorder 头部要求以 R7b patch 为基线；同上服从 prompt 的 R6 基线。由此 Phase 1 实际工作量 = R6→R7 级修复 + workorder PR-1 工程化，与 design.md §7 Phase 1 目标（"R6 patch 的 codegen 路径工程化"）自洽。

## 3. 风险与对策（Phase 1 特有）

- runner 移植风险：frozen runner 面向 armv7l+qemu+GBS sysroot（/home/linhao 路径），本环境不可直接执行。对策 = 语义保持式移植至 x86_64 宿主（重定位类型映射 R_ARM_CALL→R_X86_64_PLT32 等），移植映射表入 dev_memory，原始输出全归档。此为环境适配，不属 [ENV_BLOCKED]。
- parity 断言对"同一编译器 on/off"取值，无需未打补丁基线编译器——R6 全量构建一次即可，已按此节省一轮全量构建。
- GCC 构建工具链缺失（flex/bison/m4）：已本地源码构建至 build/tools/（属环境修复，非交付物）。
