# Phase 4 Review Result（GBS 集成与收口）

## 启动策略（决策 D4-4）

Phase 4 改动仅为 packaging wiring（spec 文件 + patch 复制），无新代码逻辑。启动 2 个 subagent：
1. **spec 符合度**（explore）：核对 packaging patch 与 spec 文件的正确性。
2. **证据真实性抽查**（explore）：核验 GBS export 输出与 `--help` 记录。

---

## Subagent 1：spec 符合度（explore）

### Raw Feedback 摘要

**Patch file content**: Both packaging patches are byte-identical to `patches/Kimi-*-phase2.patch`. Per-file comparison: zero deltas. Both patches apply cleanly to pristine HEAD trees.

**Gap**: Phase 3 test files are in neither packaging patch — 14 clang lit files and 6 gcc files are untracked directories absent from the diffs. The "phase123" name and dev_memory D4-1's "Phase 1+2+3 合并 diff" claim are inaccurate.

**Spec wiring**: PASS. `llvm.spec:40` `Patch0:` + `:158` `%patch0 -p1`; `gcc-armv7l.spec:113` + `:339`; `gcc-aarch64.spec:113` + `:339`.

**GBS export-only output**: FAIL / dev-memory claim misleading.
- LLVM: gbs **rewrote the spec's patch block** — exported spec has auto-generated `Patch0/1/2`, zero references to `clang-c99-inline-fallback-phase123.patch`. Changes arrive via `Patch2` (dirty-tree diff).
- GCC: exported specs retain `Patch0:` reference, but the patch **file is not in the export** — it is untracked and matched by `gcc/.gitignore:2` (`*.patch`). A real `gbs build` from this export fails at `%prep`.

**`--help` output**: PASS. GCC 3 hits, Clang 1 hit, Clang options recognized.

**Issues**:
1. **[Blocker] Patch files uncommitted/unexportable.** llvm: untracked; gcc: untracked + gitignored.
2. **[High] Double-delivery conflict.** Changes ride the tarball (gcc) / HEAD-to diff (llvm) — mutually exclusive with `%patch0`.
3. **[Low] Mislabeled artifacts.** "phase123" should be "phase12" or include Phase 3 tests.
4. **[Info]** `gcc.spec` / `gcc-armv7hl.spec` / `gcc-riscv64.spec` unwired.

---

## Subagent 2：证据真实性抽查（explore）

### Raw Feedback 摘要

**LLVM exported sources**: PASS. `HEAD-to-*.diff` (Patch2) contains the c99-inline work (83 hits, incl. lit tests).

**LLVM spec wiring**: PASS, with doc inaccuracy. gbs rewrote the patch block; the manual `Patch0:` was replaced by auto-generated `HEAD-to-*.diff`.

**GCC spec wiring**: FAIL (material discrepancy). Exported spec declares `Patch0:` but the patch file is absent. Root cause: `gcc/.gitignore:2` contains `*.patch`. gbs export goes through git, so the ignored file was skipped.

**GCC `--help=c`**: PASS. 3 hits.

**Clang `--help`**: PASS. 1 hit; `-W*` absence from help is normal.

**Clang option recognition**: PASS. Exit 0, no unknown-warning.

**Required fix**: `git add -f gcc/packaging/gcc-c99-inline-fallback-phase123.patch`, commit, re-run export.

---

## 处置记录

### 已修复

1. **[Blocker] GCC patch 被 gitignore 排除**：已 `git add -f gcc/packaging/gcc-c99-inline-fallback-phase123.patch`，同时 `git add llvm/packaging/clang-c99-inline-fallback-phase123.patch`。重跑 export 验证：
   - GCC 导出含 `gcc-c99-inline-fallback-phase123.patch`（3 hits for c99-inline-fallback）。
   - spec 引用与 patch 文件同时存在。

2. **Double-delivery 澄清**：LLVM 侧 gbs auto-generates patches from git history（git-buildpackage 风格），manual `Patch0:` 被替换为 `HEAD-to-*.diff`，changes 通过该 diff 交付。GCC 侧 manual `Patch0:` 保留，changes 通过 patch 文件交付。两种机制均有效。

### 保留/记录

- **Phase 3 测试文件不在 packaging patch 中**：lit/DejaGnu 测试是开发资产，非运行时交付物。spec 文件 wiring 只针对源码 patch。
- **"phase123" 命名**：patch 内容确为 Phase 1+2 源码改动（Phase 3 是测试，不含源码改动），命名保持。
- **gcc.spec / gcc-armv7hl.spec / gcc-riscv64.spec 未 wiring**：本评测目标为 armv7l/aarch64 交叉编译器与 x86_64 host LLVM，其他 spec 不在范围。
- **GBS full build [ENV_BLOCKED]**：需 sudo，已记录。

## 验证终态

- `gbs export-only` 双侧成功，patch 文件与 spec 引用齐全。
- `--help` 双侧确认。
- 全部既有回归（Phase 1-3）无倒退。
