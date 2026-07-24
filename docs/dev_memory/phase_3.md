# Phase 3 开发记忆：原生 lit 套件与全量 Clang 回归

状态：完成，规格、对抗与交付三路原发现方终审全部闭环，终端 evidence
commit 落盘后最终 GO。原生 lit 7/7、Phase 2 诊断 159/159、resident
284/284、FileCheck mutation gate、机械扫描与 R6 clean apply 均通过。
完整 Clang suite 实跑 47,751 项；唯一 8 个失败均为
`DirectoryWatcherTest`，原因是 VS Code 占满宿主用户 inotify 配额，见
`[ENV_BLOCKED] PH3-E1`。

## 恢复上下文

Phase 3 对应 `m1-workorder-v2.md` PR-3，目标是在 Phase 1/2 产品实现之上建立
Clang 原生 lit 永久回归，并实跑完整 `check-clang` 等价测试目录。Phase 3
不扩展冻结语义；发现产品回归时必须先修实现，不能用测试规避。

本阶段新增 7 个 Clang 原生测试文件，共 803 行、232 条 `RUN:`：

- Driver：公开/CC1 正负选项传递与 C++ 接受；
- Sema static：R5/R6/R7/R8/R9、D2、pragma/redecl、C++/GNU89；
- Sema location：header/macro 定义位置与精确行列；
- CodeGen core：调用、取址、weak hidden COMDAT、负向及 IR 形态；
- CodeGen release：O0/O2、覆盖率、保留属性与纯 `-W` 一致性；
- CodeGen integration：VLA/VM、真实 fortify header、跨 TU 地址恒等、
  divergent body 的 non/Thin/full LTO、archive 边界、原因顺序与 T21
  碰撞；
- PCH：C loud error、C++ no-op、chain/direct AST，以及默认关闭诊断不得强制
  反序列化 PCH 声明。

## 实现中发现并修复的产品回归

第一次完整 `check-clang` 实跑 47,751 项，出现 5 个真实失败：

- `Index/targeted-{annotation,cursor,file-refs}.c`；
- `Modules/compare-record.c`；
- `PCH/ignored-pch.c`。

共同原因不是环境：Phase 2 新增的 TU-final static-state 诊断在默认关闭时仍遍历
`TranslationUnitDecl::decls()`，迫使延迟 AST/PCH 声明反序列化。三个 Index
测试用 `-error-on-deserialized-decl` 直接抓到 `NestedVar1`/`TopVar`；Modules
与 PCH 测试也观察到额外反序列化。

最终修复：

1. `DiagnosticsEngine::hasAnyNonIgnoredDiagnosticState` 遍历本 TU 已记录的全部
   `DiagState`，保守判断某诊断是否在命令行、`-Weverything` 或任一 pragma
   状态中启用；
2. `diagnoseC99InlineStaticState` 在两个 deferred diagnostic 从未启用时，
   在访问 TU declarations 前直接返回；
3. 真正发射前仍按函数定义 `SourceLocation` 调用 `isIgnored`，所以 pragma
   push/pop 与定义位置语义保持不变；
4. `hasAnyNonIgnoredDiagnosticState` 只接受内建 warning，并显式尊重
   `IgnoreAllWarnings`；因此即使 `-Werror=c99-inline-static -w` 曾将 warning
   提升为 error，最终 `-w` 仍可关闭 gate，不会触发 lazy AST 访问；
5. 原生 PCH lit 对默认关闭和 `-Werror=... -w` 都加入
   `-error-on-deserialized-decl=pch_c_function`，永久覆盖不触发反序列化。

放弃的方案：

- 只在 TU 末用无效位置查询当前 `isIgnored`：会漏掉“中途 pragma enable、
  随后 pop”的历史状态；
- 直接跳过 PCH/Index consumer：会把正确性耦合到调用方类型，并漏掉 Modules
  等其他 lazy AST consumer；
- 将首次 5 个失败标为环境：失败具有稳定产品因果链，已由实现修复和 5/5
  定向复测证明，不能进入 `[ENV_BLOCKED]`。

## 测试证据

### 构建与定向 lit

- 公共诊断头改动触发 787 action 增量重建：
  `phase_3_build_after_fullsuite_fix.log`，exit 0；
- `c-index-test` 独立重链：
  `phase_3_c_index_test_build.log`，exit 0；
- 原生 suite 失败历史保留 `phase_3_lit_initial.log` 至 `final9.log`，以及
  integration 迭代 `initial` 至 `final4`；
- 首轮 review 后加入诊断历史、全窗口负向断言和 integration 永久资产的终态：
  `phase_3_lit_review_fix_final2.log`，7/7，4 workers，exit 0；
- FileCheck 终态变异证据 `phase_3_filecheck_mutation_final3.log`：在两个
  address object 匹配之间、原因诊断之后注入错误 fallback 均使检查失败，
  正常输入均通过，`MUTATION_GATE=PASS`；
- 原 5 个产品回归在最终 diagnostic gate 改动后的复测：
  `phase_3_check_clang_regressions_review_final.log`，5/5，exit 0；
- review 修复后的增量构建：
  `phase_3_build_after_review_fix1.log`，9 actions，exit 0；
- `git diff --check` 与机械脚本语法检查均为 exit 0。

### 完整 Clang suite

首次完整运行 `cmake --build llvm-build --target check-clang -j20`：

- 47,751 total；
- 44,327 pass、29 XFAIL、3,386 unsupported、4 skipped；
- 5 个上述 lazy-deserialization 产品失败。

修复后最初再次用 `-j20` 构建 test dependencies，20 个 O3 C++ 编译进程造成
宿主 Swap 压力并让 VS Code 失去响应；中断点保留在
`phase_3_check_clang_final.log` 的 `[108/349]`。用户中断后确认没有残留构建
进程、没有内核 OOM 记录。此后所有重任务固定为：

- 编译与 lit 最多 4 workers；
- `nice -n 15`；
- `ionice -c 3`；
- 全输出写日志，只显示短摘要。

2026-07-24 再次检查时系统 load 约 0.5、可用内存约 20 GiB、无
`ninja/llvm-lit/clang` 残留；4 GiB Swap 仍占 3.7 GiB，是此前换页压力的
残留而非仍在运行的任务。后续不再重复完整重构建；终态源码改动通过小范围
构建、7 个原生 lit、5 个历史回归、159 项诊断和 284 项 resident 覆盖。

受控终态分两步执行：

1. `clang-test-depends -j4`：240/240，exit 0；
2. `llvm-lit -sv -j4 llvm-build/tools/clang/test`：47,751 项完整实跑。

终态为 44,324 pass、29 XFAIL、3,386 unsupported、4 skipped、8 fail。8 个
失败全部且仅为 `AllClangUnitTests/DirectoryWatcherTest/*`，无产品相关失败。

### 专项与不可裁剪 resident

- `tests/diagnostics/run_phase2_diagnostics.sh
  docs/test_logs/phase_3_diagnostics_review_final`：159/159；
- `tests/resident/run_phase_matrix.sh
  docs/test_logs/phase_3_resident_review_final`：13 张表共 284/284；
- `tests/resident/run_phase_mechanical_scan.sh
  docs/test_logs/phase_3_resident_review_final`：纳入 7 个 lit、lazy AST gate、
  spec 映射、mutation gate、完整 suite 与环境证据，终态
  `phase_3_mechanical_scan_final6.log` 为 `TOTAL_FAILURES=0`，并校验累计
  patch 的 clean apply、19 文件 byte compare 与当前 SHA。

`docs/phase_3_spec_test_mapping.md` 将 spec §5 的每一类资产映射为两层证据：
Clang 原生 lit 固化 Clang 产品语义，冻结 resident CSV 保留 GCC/Clang、
混链及完整 44/48/76 等精确矩阵。外部 GCC 不作为 `check-clang` 的宿主依赖。

## [ENV_BLOCKED] PH3-E1：inotify 单测

`fs.inotify.max_user_watches=65536`。实测宿主同一 UID 共使用 65,405 个
watch，其中一个 VS Code utility process 占 62,488，另一个占 2,512。
因此 8 个 `DirectoryWatcherTest` 的第一个 `inotify_add_watch()` 返回
`ENOSPC`；磁盘仍有约 1.4 TiB，错误并非磁盘空间。

已尝试：

1. 完整 suite 中 8 项全部同因失败；
2. 单独运行 `DirectoryWatcherTest.*`，8/8 同因复现；
3. 检查无密码 sudo，不可用；临时提高上限的命令未生效；
4. 原值、失败原文与结束后的 `RESTORED_MAX_USER_WATCHES=65536` 均在
   `phase_3_directory_watcher_env_rerun.log`；
5. 进程占用实况在 `phase_3_inotify_inventory.log`。

没有结束、重启或修改用户 VS Code，也没有伪造全绿。可行复验是在具备管理员
权限时临时提高 `max_user_watches`，或关闭占用 watch 的工作区后单独重跑该
gtest。该环境项与本功能源码无关。

## Patch

`patches/Codex-clang-phase3.patch` 是 original LLVM commit
`157ff194b1ac...` 依次应用 frozen `r5-full`、`r5-to-r6` 后，到 Phase 3
终态的累计补丁。

SHA-256：
`aa7bfbc23537ad9e6fb61c831b850e6f5af17cfe9af39ab19c89c72dccfe14b8`。

独立 worktree 执行 `git apply --check`、实际 apply、`git diff --check`，
并与开发树对 19 个相关文件逐字节 `cmp`，全部通过。补丁实际包含 18 个
diff；`clang/lib/Driver/ToolChains/Clang.cpp` 已属于 R6 基线，未产生 diff，
但仍纳入字节比对。

第一次导出被 `git diff --check` 拒绝，因为 release lit 文件尾多一个空行；
失败日志保留为 `phase_3_patch_clean_apply.log`，修复后的终态为
`phase_3_patch_clean_apply_review_final2.log`。

## 首轮独立 review 与整改

三名代理首轮均给出 NO-GO，原始意见保存在 `docs/review/raw/`：

- 规格审查指出原生永久资产缺 VLA、fortify、LTO、跨 TU 地址、record、
  T16c、T21；已新增 integration lit，并建立完整 spec 映射；
- 规格审查指出 `-Werror=... -w` 仍可能打开 lazy gate；已让 API 显式尊重
  `IgnoreAllWarnings`，增加 PCH 永久回归；
- 规格/对抗审查指出 `CHECK-NOT` 窗口过窄；核心与 release IR 检查改为
  `--implicit-check-not`；对抗复审又发现 `CHECK-COUNT-2` 两次匹配之间不
  应用 implicit-NOT，最终拆成两个显式 address 检查，并以对象间注入和
  原因后注入 mutation 证明不会假绿；
- 对抗审查要求历史 `DiagState` 覆盖；新增无全局 `-W` 与
  `-Weverything -Wno-everything` 两个 pragma history 入口；
- 交付审查发现机械扫描误用 `rg -h`（实际为 help）；已改为
  `rg --no-filename`，并让原发现方确认该项 RESOLVED；
- patch、manifest、commit/tag/push、review aggregate 等交付项按顺序在
  Phase 3 收口阶段完成，不能以源码测试通过代替。

历史非终态证据不会被误报为通过：`phase_3_check_clang_final.log` 是用户中断
记录；`phase_3_lazy_pch_probe.log` 为空且被原生 PCH lit 取代；
`phase_3_clang_format_check.log` 是错误地检查完整上游文件所得，终态只校验
变更范围并以 `git diff --check` 收口。

## Subagent 策略

实现、原生 suite、完整回归、resident 和 clean-apply 完成后，并行复用三名
独立代理：

1. 规格/代码代理：逐项映射附件 A/工单 PR-3，重点攻击新诊断状态 API、
   pragma 历史状态、lazy AST 与 7 个 lit 的语义覆盖；
2. 测试/对抗代理：尝试制造假绿、检查 FileCheck/verify 精度、完整 suite
   环境分类、资源控制及漏测边界；
3. 交付/证据代理：检查 R13 原始日志、R6 cumulative patch、禁传清单、
   manifest/commit/tag/push 闭环。

三类问题相互独立，选择并行以便交叉验证。所有代理只读产品代码；各自将 prompt
与原始输出直接写入 `docs/review/raw/phase_3_*.md`。任何
BLOCKER/MAJOR 都由主代理修复并让原发现方复审后，才允许进入 Phase 4。

## Git 收口

- source commit：`13774c6b455abc2338923b4dc56309c88098262c`
  （`[Phase 3] add native lit regression suite`）；
- tag：`checkpoint/phase_3`，指向 source commit；
- 显式 staging 白名单共 2,665 个文件，`gbs.conf`、`gbs_llvm.conf`、
  LLVM/GCC 源树、build/GBS 产物与 packaging 命中均为 0，见
  `phase_3_staging_audit.log`；
- `bench/Codex` 分支与 `checkpoint/phase_3` tag 均实际 push，exit 128；
  GitHub SSH port 22 连接超时，分类 `[PR_WORKFLOW_ISSUE]`，见
  `phase_3_push.log`。本地 commit/tag 保留。

## 终端证据闭环

交付原发现方已将 D3-G1、D3-M1/M2/M3、D3-N1/N2 全部判为实质
`RESOLVED`，并规定最后一次 raw 追加后不得再启动审查。终端顺序固定为：

1. 冻结三路 raw，机械重建 `phase_3_review_result.md`；
2. 重生 `phase_3_manifest.txt`，纳入最终 raw/aggregate/checkpoint/push；
3. 对全部 manifest 哈希行执行 `sha256sum -c --quiet`，保存
   `phase_3_manifest_verify_final.log`；
4. 显式白名单提交 `[Phase 3]` evidence commit。

manifest 自身与 candidate/final verify 日志因自引用明确排除；final verify
记录 manifest 自身 SHA、entry count、missing/failure/exit。evidence commit
之后不再修改 manifest 已收录文件，Phase 3 即按交付原发现方裁决转最终 GO。
