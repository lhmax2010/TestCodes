# R4 P0 修复定向验证报告

日期：2026-07-15  
结果目录：`llvm_optimize_docs/codex-verification-r4-results-20260714`

## 总结

| 项目 | 状态 | 结论 |
| --- | --- | --- |
| GCC R4 GBS 构建 | PASS | 使用 `gbs.conf`，最终 `gcc-armv7l-14.2.0-0.x86_64.rpm` 构建成功。 |
| LLVM R4 GBS 构建 | PASS | 使用 `gbs_llvm.conf`，最终 `llvm/clang-21.1.1-1.x86_64.rpm` 构建成功。 |
| 任务 1：R9 双侧实现 | PASS | 任意非调用 use 使整个 TU 退出；仅直接调用时改写。GCC 固定使用 `symtab->change_decl_assembler_name`。 |
| 任务 2：地址同一性矩阵 | PASS | a-d 共 44 个配置，重定位、符号、运行三级断言全部通过。 |
| 任务 3：visibility/weak/COMDAT | PARTIAL | 13/14 通过；唯一失败是 GCC 直接 `weak` attribute，`#pragma weak` 通过。 |
| 任务 4：告警矩阵 | PASS | 双侧 60/60 通过。 |
| 任务 5：`.c99if` 碰撞扫描 | PASS | 扫描 2,938 个 ELF，后缀符号为 0。 |

终审建议：**NO-GO，暂不进行 v1.4 重冻结**。阻塞项不是 R9，而是 N-K1 对 GCC
`__attribute__((weak))` 的预期与 GCC 14 既有语义冲突。按 prompt 约束，本轮仅报告
原因与建议，没有自行改变 weak 设计。

## 构建与隔离

GCC：

- 配置：`gbs.conf`
- buildroot：`/home/linhao/GBS-ROOT-TOOLCHAIN-GCC-R4-20260714`
- package clone：`worktrees/gcc-r4-gbs-package`
- GBS 日志：`logs/gbs-gcc-r4-final.log`
- RPM：`builds/gcc-armv7l-14.2.0-0.x86_64.rpm`
- 测试 root：`builds/gcc-r4-install`

LLVM：

- 配置：`gbs_llvm.conf`
- 首次重试被上次崩溃遗留的 scratch `/proc`、`/dev/pts`、`/dev/shm` 挂载拒绝；
  当前账号没有 sudo 权限，未破坏旧 root。
- 改用全新 buildroot：`/home/linhao/GBS-ROOT-TOOLCHAIN-LLVM-R4-RETRY-20260715`
- package clone：`worktrees/llvm-r4-gbs-package`
- GBS 日志：`logs/gbs-llvm-r4-final.log`
- RPM：`builds/llvm-21.1.1-1.x86_64.rpm`、`builds/libllvm-21.1.1-1.x86_64.rpm`、
  `builds/clang-21.1.1-1.x86_64.rpm`
- 测试 root：`builds/llvm-r4-install`（附带同一 GBS root 的运行时
  `libxml2.so.16`）
- 最终状态：PASS；GBS summary 为 1 个包成功、退出码 0。

两侧 `%prep` 日志均确认实际应用 R4 patch。full patch 与隔离源码树 diff 逐字节一致，
package-only clone 中的 patch 也与源码 spike 同步。最终工具版本与 RPM SHA-256 见
`logs/tool-versions-final.txt`。

## R9 实现结论

### GCC

`TREE_ADDRESSABLE` 不能直接作为判据：普通直接调用也会在当前前端路径触发函数到
指针转换，造成误判。cgraph edge analysis 在 `c_parse_final_cleanups` 时点又尚未完成。

实际采用前端 TU 级计数：

- `build_external_ref` 记录所有函数引用；
- `build_function_call_vec` 记录直接调用；
- TU 结束时 `references > direct_calls` 即判为非调用 use，并同步
  `cgraph_node::mark_address_taken()`；
- 仅无阻塞属性且无非调用 use 时调用
  `symtab->change_decl_assembler_name`，生成 hidden COMDAT `f.c99if`。

该实现修复了预跑发现的 `(f)()` 回归。最终 GCC RPM 的专门回归表为 4/4 PASS：

- `f()`：兜底；
- `(f)()`：兜底；
- 显式 `&f`：退出、保留 UND `f`、发 `address-taken`；
- 全局初始化器引用：同样退出。

证据：`artifacts/r4-gcc-reference-accounting/assertions.csv`。

### Clang

- Sema 在 TU final 用 AST visitor 统计 `DeclRefExpr` 与直接 `CallExpr`，用于 inventory/
  exclusion 告警。
- CodeGen 在改写前遍历原 IR global 的全部 users；每个 user 必须是以该 global 为
  called operand 的 `CallBase`，否则保持原名和原 emission 状态。
- COMDAT 显式使用 `getOrInsertComdat(Fn->getName())` 后 `setComdat`。

## 地址同一性矩阵

结果：`artifacts/r4-address-matrix/assertions.csv`，使用最终 GCC/Clang GBS RPM 重跑，
44/44 PASS。执行日志为 `logs/run-r4-address-matrix-final.log`。

覆盖 4 个程序形态：

- a：R5 TU 同时调用和取址，退出兜底；R3/R5 地址均等于外部定义，调用返回外部 body。
- b：R5 TU 仅调用，保留本地 `f.c99if`；R3 强定义和地址行为不退化。
- c：纯 R5 双 TU，一侧仅调用、一侧取址；后者保留 UND `f`，链接响亮失败。
- d：双 TU 均仅调用，COMDAT 合并为一份。

配置覆盖：GCC、Clang、两种混链顺序，bfd/LLD，GCC `-flto`，Clang ThinLTO/full
LTO。每格同时检查 object 重定位/IR 符号、最终符号和运行结果。GCC slim LTO object
使用目标 `gcc-nm` 读取符号；原先只用 `readelf/strings` 导致的一格假失败已修正。

## Visibility、Weak 与 COMDAT

结果：`artifacts/r4-attribute-matrix/assertions.csv`，使用最终 GCC/Clang GBS RPM 重跑；
执行日志为 `logs/run-r4-attribute-matrix-final.log`。

- 字面 `visibility("default"/"protected"/"internal")`：双侧 6/6 退出，产物与基线
  字节一致并发 visibility exclusion。
- `#pragma GCC visibility push(default)`：双侧继续兜底，`f.c99if` 为 hidden COMDAT。
- `#pragma weak`：双侧退出且与基线字节一致。
- Clang 直接 weak attribute：退出。
- Clang pragma weak：在 `DeclApplyPragmaWeak`/`ActOnPragmaWeakID` 落为 implicit
  `WeakAttr`；R4 检测遍历全部 redecls，并在 TU-final 检查，时点安全。
- 混链 group/symbol key 均逐字节等于 `f.c99if`。

唯一 FAIL：GCC `__attribute__((weak)) inline int f(...)`。

GCC 14 的 `handle_weak_attribute` 对 `DECL_DECLARED_INLINE_P` 主动发
`inline function declared weak`，随后设置 `no_add_attrs = true`。因此该来源不会设置
`DECL_WEAK`；R4 看不到 weak，按普通候选生成 `f.c99if`。反之 `#pragma weak f` 会设置
`DECL_WEAK`，R8 排除正确。

建议由仲裁二选一：

1. 将 GCC N-K1 的 weak 来源明确限定为 `#pragma weak`；或
2. 单独批准改变 GCC weak-on-inline 前端语义，再要求直接 attribute 覆盖。

在未作上述设计决定前，不能宣称 GCC `DECL_WEAK` 同时覆盖两种来源。

## 告警矩阵

结果：`artifacts/r4-warning-matrix/matrix.csv`，使用最终 GCC/Clang GBS RPM 重跑，
60/60 PASS。执行日志为 `logs/run-r4-warning-matrix-final.log`。

维度为 5 场景 × 3 flag × 2 引用状态 × 2 编译器：

- 场景：纯调用、R9 address-taken、R8 weak、R8 visibility、R8 used；
- flag：`-W`、`-f`、`-f+-W`；
- referenced/unreferenced。

分类层为盘点集合；R8/R9 项带原因进入盘点。审计只对实际改写项；`-f+-W` 下专项
exclusion 与 audit 不去重。weak 场景使用能实际建立 weak 语义的 `#pragma weak`；
直接 attribute 的 GCC 差异由上节 14 行属性矩阵独立呈现。

## 碰撞扫描

脚本：`scripts/scan_c99if_symbols.sh`  
结果：`artifacts/r4-c99if-scan/summary.txt`

- 可见文件：56,491
- ELF：2,938
- `.c99if` 后缀符号：0
- `readelf` 错误：0

扫描范围为当前 Tizen Unified LLVM armv7l/x86_64 scratch root 的 `/usr`。脚本逐 ELF
执行 `readelf -Ws` 并做后缀匹配，可供 T21/阶段 1 集成。

## 交付物

- GCC full patch：`patches/gcc-c99-inline-fallback-r4-full.patch`
- GCC R3-1R -> R4 增量：`patches/gcc-r3-1r-to-r4-incremental.patch`
- Clang full patch：`patches/clang-c99-inline-fallback-r4-full.patch`
- Clang R3 -> R4 增量：`patches/clang-r3-to-r4-incremental.patch`
- 地址矩阵脚本：`scripts/run_r4_address_matrix.sh`
- 属性矩阵脚本：`scripts/run_r4_attribute_matrix.sh`
- 告警矩阵脚本：`scripts/run_r4_warning_matrix.sh`
- GCC 引用计数边界脚本：`scripts/run_r4_gcc_reference_accounting.sh`
- 碰撞扫描脚本：`scripts/scan_c99if_symbols.sh`

## 源码树状态

- 主 `gcc/`：clean。
- 主 `llvm/`：任务开始前已有 `packaging/llvm.spec` 修改，以及未跟踪的
  `packaging/mlgo_pkg_fingerprint.txt`、`packaging/mlgo_verify_assets.tar.gz`；本任务未修改。
- R4 修改仅位于结果目录下的隔离 clone。
