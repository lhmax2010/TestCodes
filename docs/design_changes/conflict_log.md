# 冻结设计冲突记录

本文件只记录，不修改冻结设计、不提出等待确认的变更。

## C-001：评测 Prompt 的 R6 起点与附件的 R7/R7b 基线

- Prompt 第 0 步：只应用 `r5-full → r5-to-r6`，得到 R6 后开始 Phase。
- `design.md` §2.3 / 附件 A 顶部 / 附件 B 顶部：分别把 R7 或 R7b 写为
  实现基线。
- 处置：以 Prompt 规定的评测过程为阶段起点，以附件 A 的终态语义为实现
  真相。R7 Clang 修复作为 Phase 1 开发增量；GCC R7/R7b 属 M4，不纳入
  Phase 1–4。

## C-002：总清单中候选化 prompt 与归档声明哈希不一致

- Prompt 要求执行 `sha256sum -c SHA256SUMS.txt`；实际文件位于
  `docs/SHA256SUMS.txt`。
- 完整检查退出 1，唯一失败项为已把候选占位符替换成 `Codex` 的 prompt；
  排除该项后清单退出 0。根归档实测 SHA-256 为
  `06c38cc99a7c0c30b2a5d9c98312d9d9668ca861a33d1950383b984fd02eda52`，
  与 Prompt 所写 `4215bb...f4b4e` 不同。
- 处置：保留完整失败、过滤通过与哈希摘要原始日志；不修改冻结输入。另执行
  R7b patch `SHA256SUMS` 和 R6 operation package `verify-delivery.sh`，
  两者均通过。

## C-003：R6 operation-package 的路径/patch 与当前 workspace 不一致

- README 示例仍引用旧目录
  `llvm_optimize_docs/codex-verification-r6-results-20260722/...`。
- 实际包位于 `docs/llvm_optimize_docs/operation-package/`。
- `run-manual-gbs-build.sh` 对当前 `llvm/` 隔离 clone 应用
  `llvm-r6-gbs-packaging.patch` 时在 `packaging/llvm.spec:28` 失败。
- 处置：该首个失败记为 `[INTEGRATION_BLOCKED]`，不能归咎 sudo。
  Phase 4 基于当前 spec 重新生成 packaging patch，并分别尝试
  export/full GBS；只有走到需要管理员权限且真实失败的步骤才记
  `[ENV_BLOCKED]`。

## C-004：D2 选择性严重度与单一公开 warning group 的默认语义

- 附件 A D2 冻结要求：R6/R7b 在阶段 2 可由
  `-Werror=c99-inline-static` 升为 error，R7a 始终为 warning。
- 对外接口只规定一个 `-Wc99-inline-static` group。若 mutable 与
  immutable 两条诊断直接共享该 group 的默认 Clang mapping，显式
  `-Werror=c99-inline-static` 会把两者一并升级，与 D2 冲突。
- 处置：不修改公开选项或冻结设计。正式诊断 builder 增加不改写诊断状态的
  per-emission warning-only cap：先按定义位置完整求值 ignored/enabled
  mapping，仅把非 ignored 的 Error/Fatal 结果钳制为 Warning。初版曾在
  TU-final 对历史位置调用 `setSeverity`，复审证明候选后有 pragma 时会逆序
  插入状态点并崩溃，已弃用。R6/R7b 继续使用 group 的通常升级语义，
  `-Wno-error=` 仍是包级逃生。专项覆盖显式/global/pragma error，以及候选
  之后、header 之后、多候选之间出现 pragma 的状态顺序反例。
