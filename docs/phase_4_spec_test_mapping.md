# Phase 4 规格—实现—证据映射

依据：`docs/design.md` Phase 4、`m1-workorder-v2.md` PR-4，以及冻结
`operation-package/README.md` 的架构模型。

| PR-4 要求 | 实现/命令 | 文件系统证据 | 结果 |
|---|---|---|---|
| packaging 入包 | `llvm.spec` 依序 `%patch0` R6、`%patch1` Phase 3 | `phase_4_packaging_patch_validation.log` | PASS |
| 不污染既有 MLGO dirty 文件 | 三个模型保持冻结 SHA-256，manifest 未修改 | `phase_4_packaging_baseline.log`、机械扫描 | PASS |
| 可移植 packaging patch | 原始 LLVM HEAD clean apply、3 文件逐字节比较 | `phase_4_packaging_clean_apply_final.log` | PASS |
| GBS source export | armv7l/aarch64/x86_64 三个预检 | `phase_4_gbs_export_*.log` | 3/3 |
| LLVM 生产包构建 | `gbs build -A x86_64 --spec llvm.spec` | `phase_4_gbs_x86_64_build.log` | exit 0 |
| RPM 可追溯 | 22 binary RPM + 1 SRPM 哈希 | `phase_4_gbs_x86_64_rpm_sha256.log` | 23/23 |
| RPM payload 身份 | 实际校验 23 个文件，并比较 clang/libclang/libLLVM payload 与解包摘要 | `phase_4_rpm_provenance_review_fix.log` | PASS |
| 双架构后端 | 永久 runner 用 RPM Clang 生成 ARMv7 与 AArch64 ELF 对象 | `phase_4_rpm_help_and_dual_target_review_fix.log` | 2/2 |
| fallback 目标语义 | 两个对象均含 weak hidden `f.c99if` 与同名 COMDAT | 同上 | 2/2 |
| `--help` 双确认 | driver 与 direct cc1 分别查询 | 同上 | 2/2 |
| R7 全套常驻断言使用 RPM 编译器 | 当前 wrapper + RPM LLVM tools 重放 13 张表 | `phase_4_rpm_resident_review_fix/` | 284/284 |
| Phase 2 诊断不回归 | 当前 wrapper 重跑并绑定顶层命令/脚本 SHA | `phase_4_rpm_diagnostics_review_fix/` | 159/159 |
| 不隐藏失败历史 | 保留包装器参数错误的首轮目录 | `phase_4_rpm_diagnostics_final/` | 155/159 已解释 |
| 机械防假绿 | 实开 RPM/payload、重算 CSV/results、扫描 commands、现场重放双目标 | `phase_4_mechanical_scan_review_fix2.log` | 0 failures |

## 架构判据说明

冻结 operation package 明确：LLVM RPM 是运行在 x86_64 开发机上的宿主
编译器，一次构建同时包含 ARM 与 AArch64 后端。因此本表的“双架构构建”
判据是：

1. x86_64 GBS LLVM RPM 成功；
2. 该 RPM 内的 Clang 分别生成 ARMv7 与 AArch64 对象；
3. 两个对象的 ELF machine 与 `f.c99if` binding/visibility 均正确。

`gbs -A armv7l/aarch64` 构建 native LLVM RPM 不属于冻结 PR-4 模型。

## 284 项常驻断言明细

| 表 | 行数 | 失败 |
|---|---:|---:|
| address_matrix | 44 | 0 |
| vla_matrix | 48 | 0 |
| warning_matrix | 76 | 0 |
| release_matrix | 12 | 0 |
| record_cells | 4 | 0 |
| extra_contracts | 25 | 0 |
| dual_compiler_contracts | 4 | 0 |
| parity_matrix | 6 | 0 |
| gnu_inline_matrix | 6 | 0 |
| attribute_matrix | 32 | 0 |
| targeted_matrix | 16 | 0 |
| reason_matrix | 6 | 0 |
| t21_scan | 5 | 0 |
| 合计 | 284 | 0 |
