# Phase 3：spec §5 → 永久测试资产映射

本映射区分两层，两层都属于交付且都必须通过：

1. **Clang 原生 lit**：随 `Codex-clang-phase3.patch` 进入 LLVM 源码树，
   `check-clang` 可直接发现；不依赖 workspace 外部 GCC；
2. **冻结全矩阵 runner**：`tests/resident/run_phase_matrix.sh`，执行
   GCC/Clang、bfd/LLD、混链、LTO 等跨工具链精确行。本阶段终态输出为
   `docs/test_logs/phase_3_resident_review_final/`，13 表 284/284。

原生 lit 必须覆盖每个 Clang 语义类别；跨 GCC/混链的排列组合不能移入
`check-clang`，否则独立 LLVM build tree 将依赖非 LLVM 编译器。它们由第二层
保留逐命令、逐行 CSV 与断言 trace，不用“代表性测试”替代。

## 映射表

| spec §5 永久资产 | Clang 原生 lit / 检查点 | 冻结全矩阵终态 |
|---|---|---|
| 地址交叉矩阵、P0 `&f` 恒等 | `CodeGen/c99-inline-fallback-integration.c`：`address-a/b/provider/main`，4 TU 实际链接运行，`ADDRESS-OBJECTS` 证明两个地址 TU 均保留原名 UND；`CodeGen/c99-inline-fallback.c`：`ADDRESS` | `address_matrix.csv`：44/44，含 GCC/Clang、bfd/LLD、双向混链、GCC LTO、Clang Thin/full LTO |
| 告警矩阵、盘点/审计/退出 | `Sema/c99-inline-fallback-static.c`；`Sema/c99-inline-fallback-location.c`；integration `REASON-ALL` | `warning_matrix.csv`：76/76；`diagnostics_review_final`：159/159 |
| Release 递归/互递归/晚用户/晚取址 | `CodeGen/c99-inline-fallback-release.c`：`RECURSIVE`、`MUTUAL`、`LATE-ADDRESS`，全局 implicit-NOT 旧原名/错误 fallback | `release_matrix.csv`：12/12 |
| annotate / coverage 元数据收尾 | release lit：`ANNOTATE`、`COVERAGE`，同时全局禁止旧原名 | `release_matrix.csv` 与 `targeted_matrix.csv` |
| R1 GNU inline 双变体 | core lit：`GNU89`、`REDECL`；Sema `TEST_NEGATIVE` | `gnu_inline_matrix.csv`：6/6 |
| 真实 `_FORTIFY_SOURCE` header | integration `fortify.c`：真实 `<stdio.h>/<string.h>`、`-Werror`、stderr=0、对象无 `.c99if` | `extra_contracts.csv` 的 `R1-fortify`；`gnu_inline_matrix.csv` 的 fortify 行 |
| R8 属性退出 | core lit `ATTR`：used/weak/visibility/section；integration `reason-all.c`：pragma weak + visibility + used + section | `attribute_matrix.csv`：32/32，覆盖 alias/ifunc/constructor/always_inline/pragma weak/三种 visibility/section |
| 原因集合规范顺序 | integration `REASON-ALL` 精确匹配 `weak,visibility,used,section,address-taken` | `reason_matrix.csv`：6/6；`extra_contracts.csv` 三个叠加原因场景 |
| divergent body | integration `div-a/b/main`：non-LTO、ThinLTO、full LTO 三个实际链接运行 | `extra_contracts.csv` 的三种 divergent 行 |
| parity / 全内联零成本 | release lit `always-inline.c`：feature on/off 对象 `cmp` | `parity_matrix.csv`：6/6，含字节、`.text` 与 `.c99if=0` |
| 纯 `-W` 字节一致 | release lit `warning-only.c`：base/warn 对象 `cmp` | `warning_matrix.csv` 与 `parity_matrix.csv` |
| T3/T3b/T3c 声明与可见性 | core lit `REDECL`；Sema `TEST_REDECL`；location lit header/macro | `extra_contracts.csv`、`targeted_matrix.csv` |
| T9 取地址退出 | core lit `ADDRESS`；integration 4 TU P0 运行时恒等 | `address_matrix.csv`、`warning_matrix.csv` |
| T16 混链逐字节一致 | integration `archive-member/main` 固化 Clang archive 边界 | `dual_compiler_contracts.csv`：4/4；`address_matrix.csv` 的双向 mixed 行 |
| T16c archive COMDAT / LLD 负向 | integration `ARCHIVE-OBJECT/SYMBOL`、link stderr=0、实际运行 | `dual_compiler_contracts.csv`：4/4 |
| VLA/VM 48 格 | integration `vla-sizeof.c`、`vla-typeof.c`（运行期地址 use→原名），`fixed-sizeof.c`、`fixed-typeof.c`（不求值→fallback） | `vla_matrix.csv`：48/48，GCC/Clang × 4 shape × O0/O2/Os × non-LTO/LTO |
| “已求值但丢弃”记录格 | integration `record-void.c`、`record-if0.c` 固化两条 Clang 期望 | `record_cells.csv`：4/4，显式保留 GCC/Clang 分歧 |
| T21 UND/`.c99if`/碰撞 | core与integration 的 `llvm-nm`；integration `COLLISION` 响亮失败且禁止 `.1` 后缀 | `t21_scan.csv`：5/5，另有 `t21_static_scan.txt`、`t21_symbol_inventory.txt` |
| C23 / `-O0` | core lit `-std=c23 -O0`；其余 IR/运行时集成均含 O0 | `extra_contracts.csv`、`targeted_matrix.csv` |
| C++ 三选项零诊断 | Driver lit 两个正/负组合；core `CXX`；PCH lit crossed PCH/direct AST | `extra_contracts.csv` 与 diagnostics 159 项 |
| C PCH loud error / lazy AST | PCH lit覆盖 generate/include/chain/direct AST；默认关闭及 `-Werror=... -w` 均配 `-error-on-deserialized-decl` | diagnostics 159 项；原 5 个 `Index/Modules/PCH` 定向回归 5/5 |
| pragma 历史 `DiagState` | Sema `TEST_PRAGMA_HISTORY`：无全局 `-W`、`-Weverything -Wno-everything` 两入口，warning/error 后 pop；`TEST_WEVERYTHING` | diagnostics 159 项的定义位置与 pragma 组合 |

## 终态原生文件与执行

原生文件：

1. `clang/test/Driver/c99-inline-fallback.c`
2. `clang/test/Sema/c99-inline-fallback-static.c`
3. `clang/test/Sema/c99-inline-fallback-location.c`
4. `clang/test/CodeGen/c99-inline-fallback.c`
5. `clang/test/CodeGen/c99-inline-fallback-release.c`
6. `clang/test/CodeGen/c99-inline-fallback-integration.c`
7. `clang/test/PCH/c99-inline-fallback.c`

终态定向命令用 `llvm-lit -sv -j4` 运行上述 7 文件，见
`docs/test_logs/phase_3_lit_review_fix_final2.log`，7/7。负向断言先对
exclusion IR 与 fallback IR 做尾部注入；终态又在第一个 address object 与
第二个 `U f` 之间注入错误 fallback、在原因诊断之后注入错误 fallback，
FileCheck 均按预期非零，见
`docs/test_logs/phase_3_filecheck_mutation_final3.log`。

冻结全矩阵终态：

```text
address 44, VLA 48, warning 76, release 12, record 4,
extra 25, dual 4, parity 6, GNU inline 6, attribute 32,
targeted 16, reason 6, T21 5 = 284/284
```

原始命令在 `commands.log`，每条 shell 断言在 `assertion_trace.log`，各表 ID、
状态和细节在对应 CSV；机械扫描同时验证行数、唯一 ID 与零 failure。
