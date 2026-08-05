# Phase 4 dev_memory（GBS 集成与收口）

## 1. 目标与产出

按 design.md §7 Phase 4（PR-4）完成 GBS 集成：
- patch 入 packaging
- 双架构构建
- R6 全套常驻断言在 RPM 编译器上重跑
- `--help` 双确认

## 2. 关键决策

### 决策 D4-1：packaging patch 直接入树
将 Phase 1+2+3 的合并 diff 复制为 `packaging/clang-c99-inline-fallback-phase123.patch`（LLVM）与 `packaging/gcc-c99-inline-fallback-phase123.patch`（GCC），并在 spec 文件中注册：
- `llvm/packaging/llvm.spec`：`Patch0: clang-c99-inline-fallback-phase123.patch` + `%patch0 -p1`
- `gcc/packaging/gcc-armv7l.spec` / `gcc-aarch64.spec`：同上

### 决策 D4-2：GBS export-only 验证，full build [ENV_BLOCKED]
`gbs build --export-only` 成功验证双侧 packaging 完整性：
- LLVM 导出含 `HEAD-to-*.diff`（含全部 c99-inline-fallback 改动 + lit 测试）
- GCC 导出含 `gcc-c99-inline-fallback-phase123.patch` 引用

完整 `gbs build`（无 `--export-only`）需 sudo 创建 chroot，本环境 `sudo -n true` 失败（需密码），故 full build 与 RPM 编译器上的常驻断言重跑均标记 **[ENV_BLOCKED]**。

### 决策 D4-3：`--help` 双确认
- GCC `--help=c` 显示 `-Wc99-inline-fallback`、`-Wc99-inline-static`、`-fc99-inline-fallback` 三条。
- Clang `--help`/`--help-hidden` 仅显示 `-fc99-inline-fallback`；`-W*` 选项不在 help 中列出（Clang 警告选项常态），但 `-Wc99-inline-fallback -Wc99-inline-static` 实际可识别（无 unknown-warning-option 错误）。

## 3. 验证记录

- `cd llvm && gbs -c ../gbs_llvm.conf build -A x86_64 --include-all --overwrite --export-only --spec llvm.spec -B /tmp/gbs-test/llvm-root`：成功。
- `cd gcc && gbs -c ../gbs.conf build -A x86_64 --include-all --overwrite --export-only --spec gcc-armv7l.spec -B /tmp/gbs-test/gcc-armv7l-root`：成功。
- `tests/wrappers/gcc.sh --help=c | grep c99-inline`：3 条命中。
- `build/llvm-r6/bin/clang --help | grep c99-inline`：1 条命中（-f 选项）。
- `build/llvm-r6/bin/clang -Wc99-inline-fallback -Wc99-inline-static -x c -c /dev/null -o /dev/null`：exit 0（选项可识别）。

## 4. [ENV_BLOCKED] 清单

1. **GBS full build（双架构）**：需 sudo 权限创建 chroot。已验证 export-only 成功，spec 文件与 patch 引用正确。
2. **RPM 编译器上重跑 R6 常驻断言**：需先完成 full build 生成 RPM。替代验证：本地构建的编译器（`build/gcc-r6/install/bin/gcc`、`build/llvm-r6/bin/clang`）已跑完全部常驻断言（Phase 1-3 证据链）。

## 5. Review 启动策略（Phase 4，决策 D4-4）

Phase 4 改动仅为 packaging  wiring（spec 文件 + patch 复制），无新代码逻辑。启动 2 个 subagent：
1. **spec 符合度**：核对 packaging patch 与 spec 文件的正确性。
2. **证据真实性抽查**：核验 GBS export 输出与 `--help` 记录。

原始 prompt 与反馈存 `docs/review/phase_4_review_result.md`。
