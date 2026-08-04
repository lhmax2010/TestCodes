# tests/ — 移植版常驻回归套件（Kimi）

冻结 runner（`docs/llvm_optimize_docs/verification/r7/scripts/`）面向
armv7l-tizen + qemu-arm + GBS sysroot（/home/linhao 绝对路径），本评测环境
不可直接执行。本目录为其 **x86_64 宿主语义保持移植**。

## 移植映射表（逐条决策留痕）

| 冻结形态 | 本环境形态 | 理由 |
|---|---|---|
| `--target=armv7l-tizen-linux-gnueabi --sysroot=<GBS>` | 宿主原生 x86_64 | 无 ARM sysroot；断言对象为符号/重定位/诊断语义，与目标无关 |
| `qemu-arm-static -L sysroot` 运行 | 原生执行 | 同上 |
| `$TARGET-objdump` / 交叉 readelf | 宿主 `objdump`/`readelf` | 工具语义相同 |
| `R_ARM_CALL\|R_ARM_JUMP24`（直呼重定位） | `R_X86_64_PLT32` | x86_64 直呼经 PLT32 |
| `R_ARM_ABS32\|R_ARM_GOT32\|R_ARM_GOT_PREL`（地址物化） | `R_X86_64_(REX_)?GOTPCRELX?\|R_X86_64_32S?\b` | x86_64 PIE 取址经 GOT |
| GBS ld.lld（sysroot 内） | `build/llvm-r6/bin/ld.lld` | 本构建产物 |
| 交叉 `$TARGET-ld`（bfd，`-m armelf_linux_eabi`） | `/usr/bin/ld`（默认 elf_x86_64，`-m` 去除） | 宿主 bfd 链接器 |
| ARM `_start` 汇编 stub | x86_64 重写（`tests/fixtures/*.S`） | 语义逐条对齐原 stub |
| 输出落 `verification/` 内 | 输出落 `tests/results/` | 冻结目录只读 |

断言逻辑（pass/fail 判定、格数、期望值）逐格保留，不裁剪。每个 ported
runner 头部注明来源与映射。原始输出（compile/link/run/symbols/reloc/
disasm 日志）全部归档于 `tests/results/` 供评审核查。

`run_r5_inline_parity.sh` 的语料直接只读引用本工作区
`llvm/compiler-rt/lib/builtins`（即冻结 corpus.txt 所列三源的同树文件），
不复制进 `tests/fixtures/`。

## 工具链附注

宿主无 `rg`（ripgrep）：全部 ported runner 统一使用 `grep -E`（含原来的
负向 vacuous-pass 陷阱——`rg 缺失 && diag=fail || true` 会使负向检查空转，
移植与评审须对此保持警惕）。冻结 runner 原文保留 `rg` 之处均已改写。
