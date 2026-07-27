# dev_memory · 第 0 步 基线化（2026-07-27）

## 0.1 基线完整性校验

- 命令：`cd docs && sha256sum -c SHA256SUMS.txt`（后台实跑，原始日志 `/tmp/sha256_check.log`，归档见 manifests/phase_0）
- 结果：除 `benchmark-full-autonomy-prompt.md` 外全部 `: OK`。
- 唯一不匹配项判定：**预期内**。prompt 自身使用说明 §1 载明"组织者只需替换 `{CANDIDATE_ID}`（本卷=Kimi）后再分发"，故 prompt 文件逐字节不同于封包校验值属各候选共有现象，不影响基线一致性证明。

## 0.2 树状态哈希（patch 应用前后）

| 树 | HEAD | 状态 |
|---|---|---|
| llvm/ 应用前 | `157ff194b1acebec5a9ca7bb3af66c3c45d11847` (tree `dee7a7c8b6ce3386247ef5f5b368fde4fac8366d`) | `git status` 0 行，干净 |
| gcc/ 应用前 | `c7b009d4bfb62e6d798f6c37165765668bf5a10c` (tree `d20677db7e3aad69e0f29a5433f9f5593157aa13`) | 干净 |
| llvm/ R6 应用后 | HEAD 不变 + `git diff` SHA-256 = `670e0153a834df628505d61b800e4f72929f677fbaf159fd92db43c7379330bd` | 6 文件 +238 行 |
| gcc/ R6 应用后 | HEAD 不变 + `git diff` SHA-256 = `a3c0affb0ec6283aeccd8fb50c78d583ea85b9ff5168251a5155dd489b557b34` | 5 文件 +308/-1 |

应用顺序严格 `r5-full` → `r5-to-r6`，每步先 `git apply --check`。两侧四件全部一次通过，无 fuzz 无 offset 问题。

## 0.3 决策留痕（本步）

- **D0-1 基线版本取舍**：design.md §2.3 / docs/README.md 称"实现基线 = R7b full patch"，评测 prompt 第 0 步明确"依序应用 r5-full → r5-to-r6 得到 R6 基线后再开始 Phase 开发"。选择：服从 prompt（任务直接指令，且其"评测模式改写"条款声明覆盖冲突条款；R6→生产态的工程化正是被评测对象）。与 design.md 的此冲突记入 `design_changes/conflict_log.md`。
- **D0-2 r6-to-r7 / r7 / r7b patch 的使用政策**：patches/ 目录内存有后续轮次 patch（组织者为可审计性附带，见 docs/README.md "included for auditability"）。决定：**不作为实现输入阅读/套用**——Phase 1–2 的 R7 级修复（spec §3.2/§3.4 已以规范文字钉死：R0 显式排除、R9 逐 Use `isCallee` 判据、≥1 直呼前置、GCC _Generic 去重等）与 M1 新增面（-Wc99-inline-static 全套、R2 note、C++ 静默、PCH 响亮报错、lit 套件、packaging）均由 spec 驱动自行实现。此政策保评审可还原真实开发过程。
- **D0-3 构建配置**：LLVM = Release + assertions ON + targets X86/AArch64/ARM + projects clang;lld（lld 为 T16/T16c LLD 链接负向断言所需，宿主仅有 ld.gold 无 ld.lld）。GCC = `--enable-languages=c --disable-bootstrap --disable-multilib --disable-libsanitizer`（验证行为等效、省时；非 bootstrap 对 C 前端 codegen 判定无影响）。构建目录 `build/`（上传禁止项，.gitignore 覆盖）。
- **D0-4 GBS 预判**：`sudo -n true` 需密码 → chroot 型 `gbs build` 预计 [ENV_BLOCKED]；将在 Phase 4 实跑 `--export-only`（非特权）与完整 `gbs build`（取证）后按规约处置，替代验证 = 本地构建编译器跑全部常驻断言。

## 0.4 构建（后台任务 bash-1t8dwyno）

顺序链：LLVM configure→ninja clang lld FileCheck not count（-j16, LINK_JOBS=2）→ GCC configure→make&&install（-j16）。日志 `build/build-chain.log`。完成状态待回填。
