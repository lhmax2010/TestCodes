# Phase 4 开发记忆：GBS packaging 与 RPM 终态验证

状态：完成。实现、本地验证、规格/对抗/交付三路原发现方最终均为 GO；
source commit/tag、push 尝试、terminal manifest/verify 与 evidence commit
按交付终审规定在本地闭环。Phase 4 对应 `m1-workorder-v2.md` PR-4，只负责
把 Phase 1–3 的累计 Clang 改动接入 `llvm/packaging`、构建生产形态 RPM，
并用该 RPM 内的编译器重跑常驻断言。

## 冻结架构模型与范围决策

工单中的“双架构构建”必须结合冻结操作包
`docs/llvm_optimize_docs/operation-package/README.md` 解读：

- LLVM 包只执行一次 `gbs build -A x86_64 --spec llvm.spec`；
- 产物是运行在 x86_64 开发机上的宿主编译器 RPM；
- spec 的 `LLVM_TARGETS_TO_BUILD='X86;ARM;AArch64;BPF'` 同时构建 ARM 与
  AArch64 后端；
- armv7l/aarch64 的双架构出口由 RPM Clang 实际生成两种目标对象并检查
  ELF machine 与 fallback 符号完成，不是再构建两套 native LLVM RPM。

最初曾考虑额外执行 `gbs -A armv7l` 和 `gbs -A aarch64`。对照操作包后放弃：
这与冻结的“x86_64 host compiler”模型冲突，还会无意义地再消耗两轮完整 LLVM
构建资源。三个架构的 `--export-only` 预检仍已执行并保留日志，但正式包按规范
只构建 x86_64 一次。

`docs/design.md` Phase 4 骨架写“R6 全套常驻断言”，而它指定为控制细节的
附件 B/工单 PR-4 写“R7 全套常驻断言”。冻结文档不在本阶段直接修改；按
design 自身“细节以附件 B 为准”的规则采用更严格的 R7 口径，并完整执行
13 张表 284 项。

## Packaging 实现

Phase 4 开始前，`llvm/packaging` 状态为空。基线与三个 MLGO 模型哈希记录在
`phase_4_packaging_baseline.log`。只做以下 3 个文件变更：

1. `llvm.spec` 注册并依序应用：
   - `Patch0: clang-c99-inline-fallback-r6-full.patch`
   - `Patch1: Codex-clang-phase3.patch`
2. Patch0 从冻结 operation-package 逐字节复制；
3. Patch1 从 Phase 3 累计交付 patch 逐字节复制。

没有修改 `llvm.manifest` 或三个 MLGO 模型。机械验证证明原始 LLVM 依次应用
Patch0、Patch1 后，19 个产品/测试文件与 Phase 3 开发树逐字节相同。

根仓库不上传 LLVM 源码树，故 packaging 改动导出为
`patches/Codex-llvm-packaging-phase4.patch`：

- SHA-256：
  `6cc16424e71ffb6e5b383c6bc3df6c639c8a867c611769d9a0b3c3cd2799f7b4`；
- 75,626 bytes，3 个文件；
- 在 detached 原始 LLVM HEAD `157ff194b1ac...` 上
  `git apply --check`、实际 apply、`llvm.spec` diff check 及 3 文件逐字节
  比较全部通过，见 `phase_4_packaging_clean_apply_final.log`。

clean apply 时 Git 报 41 条 whitespace warning。它们来自“补丁中嵌入冻结
补丁”时 Patch0/Phase3 patch 的空白上下文行；修改会破坏冻结补丁的逐字节
哈希。`llvm.spec` 自身 `git diff --check` 为 0，产品源码的累计 Phase 3 patch
也已有独立 clean-apply/diff-check 证据，因此保留原字节并如实披露。

## GBS 构建

为避免污染开发树，在忽略目录 `GBS-PHASE4-Codex/llvm-package` 建独立包克隆，
应用 packaging 改动后提交临时构建 commit。armv7l、aarch64、x86_64 三种
`--export-only` 均 exit 0。

正式命令形状：

```text
timeout 7200 ionice -c3 nice -n15 gbs -c gbs_llvm.conf build \
  -A x86_64 --include-all --overwrite \
  --define mlgo_build_jobs=4 --define _smp_mflags=-j4 \
  --spec llvm.spec -B GBS-PHASE4-Codex/buildroots/x86_64
```

构建完成 7,441/7,441 Ninja actions，耗时 4,326 秒，GBS exit 0，
`Total succeeded built packages: (1)`。生成 22 个二进制 RPM 和 1 个 SRPM，
23 个 SHA-256 全部记录在 `phase_4_gbs_x86_64_rpm_sha256.log`。关键产物：

- clang RPM：
  `074ca9b63342338d0291c55e7b8a26490e5a6af4a377ab3162c93cedb24bb248`；
- libllvm RPM：
  `f8f61974e110f6ffc752372a9c999db0cd5d3f5ea1bba25b875aff8889e09058`；
- llvm RPM：
  `ffe2fce1ee1afb1f4ab6f437854343fedc02b9c97aa322350c183a2d88259001`。

RPM 只解包到忽略目录用于测试，不上传。为在 Ubuntu 宿主运行 Tizen RPM
Clang，还从同一 GBS cache 解出 `libxml2.so.16`。最终 `ldd` 无 `not found`，
版本为 Clang 21.1.1，编译器二进制 SHA-256 为
`bfacd9dca08bab6adf444fd63c8af1af381af693a10c46fd2f0f1e3ccf3d46b1`。

对抗审查后新增 `tests/phase4/run_rpm_provenance_check.sh`，不再只相信哈希日志：
它实际打开并校验 22 个二进制 RPM 与 1 个 SRPM，将 RPM payload 中
`clang-21`、`libclang-cpp.so.21.1`、`libLLVM.so.21.1` 的摘要与解包文件逐项
比较，并记录 wrapper/三个 runner 的当前 SHA。终态
`phase_4_rpm_provenance_review_fix.log` 全部 PASS。

## RPM 编译器验证

`tests/phase4/rpm-clang-wrapper.sh` 只负责设置解包根、动态库、resource dir 与
测试目标，实际执行的始终是 RPM 中的 `/usr/bin/clang`。

### `--help` 与双目标

永久 runner `tests/phase4/run_rpm_help_and_dual_target.sh` 与终态日志
`phase_4_rpm_help_and_dual_target_review_fix.log` 同时证明：

- driver `--help` 可见 `-fc99-inline-fallback`；
- 直接 `-cc1 --help` 也可见该选项；
- ARMv7 目标对象的 ELF machine 为 ARM，`f.c99if` 为 weak hidden；
- AArch64 目标对象的 ELF machine 为 AArch64，`f.c99if` 为 weak hidden。
- 两个对象均存在名为 `[f.c99if]` 的 COMDAT group。

### 不可裁剪常驻断言

用 RPM Clang 与 RPM 内的 `llvm-readelf`、`llvm-ar`、`llvm-objdump` 重跑
`tests/resident/run_phase_matrix.sh`，13 张表共 284/284：

- address 44、VLA 48、warning 76、Release 12；
- record 4、extra 25、dual 4、parity 6、GNU inline 6；
- attribute 32、targeted 16、reason 6、T21 5。

全部 failed=0。对抗审查指出首次终态早于 wrapper 最后修改时间，故用当前
wrapper 串行重放到 `phase_4_rpm_resident_review_fix/`：耗时 24 秒，顶层命令、
RPM Clang SHA、wrapper SHA、runner SHA 均写入对应 console；700 条子命令中
331 条 Clang 调用全部且仅通过 RPM wrapper，没有 developer-tree/system
Clang。13 个 CSV 重新校验精确 header、唯一非空 ID、280 个 `pass` 与 4 个
明确 `record`，合计 284。

### 诊断矩阵与包装器失败历史

首次 RPM 诊断复跑为 155/159。4 个失败全部是 direct `-cc1` 的包装器错误：
包装器传入 `-resource-dir=<path>`，cc1 要求 `-resource-dir <path>`。该失败
不属于编译器产品，但原始目录 `phase_4_rpm_diagnostics_final/` 保留。

修正包装器后新建终态目录 `phase_4_rpm_diagnostics_final2/`，159/159、
failed=0。没有覆盖或删除失败历史。最初因常驻矩阵不走 direct cc1，没有为
这次参数修正重复 284 项；对抗审查随后指出这会留下 wrapper 字节时序缺口，
因此仍以当前 wrapper 完整重放 284 项来关闭 provenance。

对抗审查要求把可变 wrapper 与顶层 RPM root 绑定后，又以当前 wrapper 重放到
`phase_4_rpm_diagnostics_review_fix/`。console 记录完整顶层命令、RPM Clang/
wrapper/runner SHA；从 `results.csv` 重算得到 159 个唯一名称、状态全部
`PASS`，67 条 Clang 命令全部走 RPM wrapper。

### 机械验收

`tests/phase4/run_phase4_mechanical_scan.sh` 从文件系统重新验证架构模型、
packaging 顺序和字节身份、MLGO 哈希、GBS 结果、23 个 RPM 实物与 payload、
driver/cc1 help、双目标对象与 COMDAT、284 项 resident 与 159 项诊断。

首轮有 3 个扫描器自身失败：两个冻结命令跨行而正则只看单行；依赖日志记录
完整 `ldd` 而非预设标记。修正为跨行结构判断与“无 `not found`”后，终态
规格审查期间补齐 help/双目标命令封套后，`final3` 曾为 0；对抗审查随后证明
当时 CSV 检查只拒绝小写 `fail`，可被任意 `error` 行骗过，并且未实际打开
RPM，定为 MAJOR。最终机械门禁改为：

- 实际 `sha256sum -c` 23 个 RPM/SRPM，比较 3 个 payload/extracted 摘要；
- 临时目录现场重放 help/双目标/COMDAT runner；
- 对 13 个 CSV 检查精确 header、row count、唯一 ID 与合法状态集合；
- 从 resident/diagnostics commands 检查 331/67 个 wrapper 调用且无开发树
  Clang；
- 从 diagnostics `results.csv` 重算 159 个唯一 PASS；
- 将当前 RPM Clang、wrapper、runner SHA 与重放 console 绑定。

终态 `phase_4_mechanical_scan_review_fix2.log` 为 `TOTAL_FAILURES=0`。全部历史
机械日志保留，不把旧的弱门禁继续称为终态。

## 资源事故与控制

用户报告 VS Code 再次无响应后立即停止后续重任务并检查系统：

- 没有 `gbs/ninja/cmake/clang/make` 残留进程；
- CPU 约 98% idle，可用内存约 19 GiB；
- 4 GiB Swap 仍接近占满，但连续 vmstat 没有持续 swap-in/out；
- 一个 Chromium-EFL `git clone` 来自独立的长期 shell，不是本任务进程，
  未擅自终止。

Phase 3 历史 `check-clang -j20` 是有直接日志与时间点的首次已证压力源；
Swap 不会在压力消失后立即主动清空。但本次卡顿前 Phase 4 还连续运行了
4,326 秒的 `-j4` LLVM GBS，`nice/ionice` 不限制内存，它也可能继续贡献桌面
换出。事后单次快照无法在两者之间作唯一归因，因此不再把 Phase 3 写成唯一
根因。

报告之后的策略进一步收紧：不再启动错误的额外 target-native LLVM 构建；
如确有后续重任务则严格串行、最多 2 workers，可用内存低于 8 GiB 或持续换页
立即中止。实况与策略保存在
`phase_4_resource_control_after_user_interrupt.log`；对抗审查纠正唯一归因后的
终态分类保存在 `phase_4_resource_attribution_review_fix.log`。

## 独立审查策略

实现和测试证据完成后复用三名相互独立的原 Phase 3 审查代理：

1. 规格/packaging：核对 PR-4、冻结架构模型、patch 顺序与 MLGO 隔离；
2. 对抗/测试：攻击 RPM 来源、包装器、双目标与 284/159 断言的假绿空间；
3. 交付/证据：检查 patch clean apply、禁传范围、manifest、commit/tag/push。

每名代理的 prompt 与未经主代理改写的原始反馈写入
`docs/review/raw/phase_4_*_review.md`；BLOCKER/MAJOR 必须由原发现方复审闭环
后才允许 Phase 4 完成。

实际结果：

- 规格首审 GO，仅 1 个 MINOR：开发记忆笔误及冻结 design R6/控制工单 R7
  命名漂移。笔误已修，漂移依 design 的附件优先规则按 R7 执行并披露，
  原发现方复审为 0/0/0 GO；
- 对抗首审 NO-GO：P4-A1 MAJOR 指出旧机械门禁可接受伪造 CSV/缺失 RPM；
  P4-A2/A3/A4 指出 wrapper 时序、COMDAT 持久化和唯一资源归因。完成 RPM
  provenance、当前 wrapper 284/159 重放、COMDAT 与结构化门禁后，原发现方
  将四项全部判为 RESOLVED，0/0/0 GO；
- 交付首审未发现产品/现有证据 BLOCKER/MAJOR；D4-G1 仅登记尚未按顺序生成
  的 commit/tag/push/manifest。实物生成后原发现方将 D4-G1 判为
  RESOLVED、0/0/0，并裁定冻结 raw 后执行 aggregate→terminal manifest→
  final verify→cached audit→evidence commit 即自动最终 GO，不再启动审查。

三份 raw 由 `tests/phase4/build_phase4_review_aggregate.sh` 按固定顺序机械
拼入 `docs/review/phase_4_review_result.md`。

## [ENV_BLOCKED] 与 Git 交付状态

Phase 4 的 GBS 构建没有环境阻塞，正式 RPM 已成功生成并用于完整验证。

- source commit：
  `d14b283f6a1a966995989753258ee4f91d2304d9`
  （`[Phase 4] integrate GBS RPM packaging and verification`）；
- `checkpoint/phase_4` 精确指向该 source commit；
- commit 含 2,832 个白名单文件，禁传命中 0；
- `bench/Codex` 分支与 `checkpoint/phase_4` tag 均实际 push，exit 128；
  本次原始错误是 GitHub `Permission ... denied to deploy key`，分类
  `[PR_WORKFLOW_ISSUE]`，见 `phase_4_push.log`。它与 Phase 3 的 SSH port 22
  timeout 是不同的实际失败，不互相代写。

交付原发现方终审后，三路 raw 冻结并机械重建 aggregate；terminal manifest
对全部候选交付文件重算 SHA-256，final verify 与 evidence cached forbidden
audit 均为 0，最后由本地 evidence commit 收口。`checkpoint/phase_4` 继续
指向 source commit，不因证据尾部移动。
