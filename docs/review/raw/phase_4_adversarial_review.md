# Phase 4 独立对抗/测试审查

## PROMPT 原文

> 开始 Phase 4 独立对抗/测试审查。请只读审查（除了你自己的 raw 审查文件，不得修改产品、测试、其他文档）：重点尝试击穿 RPM provenance 与假绿空间。核对 GBS log/RPM hashes/extracted runtime，tests/phase4/rpm-clang-wrapper.sh 是否确实调用 RPM clang，driver/cc1 help，ARM/AArch64 ELF machine 与 weak hidden fallback，13 表 284 项是否全由 RPM 编译器执行，诊断 155/159→159/159 的包装器修复是否合理，tests/phase4/run_phase4_mechanical_scan.sh 是否可能漏报/误报，以及资源控制结论。检查实际文件与原始 CSV/log，不接受汇总声明。把本消息作为 PROMPT 原文、完整未经主代理改写的审查、BLOCKER/MAJOR/MINOR、路径/行号/证据、最终 GO/NO-GO 直接写入 docs/review/raw/phase_4_adversarial_review.md。发现 BLOCKER/MAJOR 请给可复现步骤。完成后只通知我路径与结论。

## 审查方式与结论摘要

本次未启动构建或测试，也未修改产品、测试和其他文档。除了逐行读取脚本、
原始 CSV/log 外，执行的均是只读查询：`sha256sum`、`rpm -qp --dump`、
`llvm-readelf`、`file`、`stat`、`rg`、`awk`。

结论：

- BLOCKER：0
- MAJOR：1
- MINOR：3
- 最终结论：**NO-GO**

NO-GO 的原因不是发现 RPM 产品语义错误。相反，当前留在工作区的实物经人工
交叉核验是自洽的。阻断项是机械门禁声称验证“RPM 本身和所有下游断言”，实际
却主要只验证可编辑日志中的 PASS 字符串、行数和“不含 `,fail,`”；因此
`TOTAL_FAILURES=0` 不能承担 RPM provenance/防假绿终态证据。该项可用轻量
只读校验和一次串行、约 26 秒的 resident 重放闭环，不需要重跑 72 分钟 GBS。

## 已确认成立的实物证据

### 1. GBS 构建与 package source

- `docs/test_logs/phase_4_gbs_x86_64_build.log:1` 记录完整命令，含
  `timeout 7200`、`nice -n15`、`ionice -c3`、`mlgo_build_jobs=4` 和
  `_smp_mflags=-j4`。
- 同日志 `:9` 从 tree
  `4f8b70ce1b12c57af36e42d59b3adc7327cd6bc8` 导出；当前
  `GBS-PHASE4-Codex/llvm-package` 的 HEAD 是
  `d9c4bca11ce96371d0d7f007146dc638bdcafbaf`，其 tree 正是该值。
- 当前 package clone、GBS export source 和 `llvm/packaging` 中的两个补丁
  哈希一致：
  `clang-c99-inline-fallback-r6-full.patch =
  670e0153a834df628505d61b800e4f72929f677fbaf159fd92db43c7379330bd`，
  `Codex-clang-phase3.patch =
  aa7bfbc23537ad9e6fb61c831b850e6f5af17cfe9af39ab19c89c72dccfe14b8`。
- 构建日志 `:3092` 是 `ninja -j 4`，`:10625` 到达
  `[7441/7441]`，`:17017-17039` 写出 22 个二进制 RPM 和 1 个 SRPM，
  `:17054` 成功包数为 1，`:17066-17068` 是 exit 0、4326 秒。
- 冻结架构口径成立：`docs/llvm_optimize_docs/operation-package/README.md:28-32`
  明确 LLVM 是一次构建的 x86_64 宿主编译器，包含 ARM/AArch64 后端。因此
  Phase 4 不需要另造 armv7l/aarch64 native LLVM RPM。

### 2. RPM 哈希、payload 与 extracted runtime

- 对 `docs/test_logs/phase_4_gbs_x86_64_rpm_sha256.log:3-25` 的 23 行逐行
  重新执行 `sha256sum -c`，当前 22 个 RPM 和 1 个 SRPM 全部 `OK`。
- clang RPM 实物 SHA-256 确为
  `074ca9b63342338d0291c55e7b8a26490e5a6af4a377ab3162c93cedb24bb248`。
- `rpm -qp --dump` 给出的 payload 摘要与当前解包文件相同：
  `/usr/bin/clang-21 =
  bfacd9dca08bab6adf444fd63c8af1af381af693a10c46fd2f0f1e3ccf3d46b1`，
  `/usr/lib64/libclang-cpp.so.21.1 =
  d0b1f512ce8e52c0138d310874d2889a523ac6fea7bb9212419537d0b960d076`；
  libllvm RPM 中 `/usr/lib64/libLLVM.so.21.1 =
  1bc6eb039b9520c30281fa96957d1eea34cc962213b5f3551d5556172caa3e0c`。
  对解包文件直接 `sha256sum` 得到完全相同的三个值。
- `docs/test_logs/phase_4_rpm_runtime_dependencies.log:3-14` 的动态依赖均已解析，
  libclang-cpp、libLLVM、libxml2 都指向 extracted root；`:16-20` 是
  Clang 21.1.1 和该 extracted root 的 InstalledDir/config。

### 3. wrapper、help 与双目标对象

- 当前 `tests/phase4/rpm-clang-wrapper.sh:4` 强制要求 `RPM_CLANG_ROOT`；
  `:14` 和 `:21` 两条分支都直接 `exec
  "$RPM_CLANG_ROOT/usr/bin/clang"`，没有 developer-tree fallback。
  `:9-10` 只给 extracted libs/bin 提供优先路径。
- `tests/phase4/run_rpm_help_and_dual_target.sh:17-27` 会逐条打印实际 wrapper
  命令并显式传递 RPM root/target；`:33-41` 分别重放 driver/cc1 help，
  `:43-65` 分别产生并检查 ARM/AArch64 对象。
- 最新 `docs/test_logs/phase_4_rpm_help_and_dual_target_final2.log:3-18` 有 6 条
  完整命令、两条 help 命中以及两种 machine/weak hidden 输出。
- 对最新对象再次只读检查：
  `GBS-PHASE4-Codex/rpm-help-dual-replay-final/armv7l.o` 是 ARM，
  `f.c99if` 为 `FUNC WEAK HIDDEN`，并存在 `[f.c99if]` COMDAT group；
  `aarch64.o` 是 AArch64，也满足同样三项。

### 4. resident 284 项的真实含义

- 13 个 CSV 的数据行数精确相加为 284；逐行统计为 280 个 `pass` 和
  `targeted_matrix.csv:14-17` 的 4 个预期 `record`，没有 `fail`。
- `docs/test_logs/phase_4_rpm_resident_final/commands.log` 共记录 700 条命令：
  331 条直接调用 `tests/phase4/rpm-clang-wrapper.sh`，276 条调用 `gcc_r6`，
  4 条调用 extracted RPM `llvm-ar`，其余为执行生成程序。未发现
  `llvm-build/bin/clang` 或直接 `/usr/bin/clang` 的编译命令。
- `tests/resident/run_phase_matrix.sh:33-50` 明确按 cell 在 Clang 与 GCC 间
  分流；`:59-64` 是先记命令再执行。故可成立的结论是“所有 Clang cell 都走
  RPM wrapper”；“284 个 assertion 全部由 RPM Clang 编译”若按字面理解则
  不成立，因为冻结矩阵本来就包含 GCC、混链、静态盘点和 4 个 record cell。

### 5. 155/159 到 159/159

- 首轮的 4 个失败可在
  `docs/test_logs/phase_4_rpm_diagnostics_final/results.csv` 直接定位为
  `pch-chain-blocked.diag`、`pch-cxx-chain-options.rc`、
  `pch-cxx-direct-ast-options.rc`、`pch-direct-ast-blocked.diag`。
- 四个对应 stderr 的第一行均为
  `unknown argument: '-resource-dir=<extracted path>'`，不是产品诊断差异。
- 当前 wrapper 的 cc1 分支在
  `tests/phase4/rpm-clang-wrapper.sh:14-17` 使用两个 argv：
  `-resource-dir "$resource_dir"`。终态相同四项通过，原失败目录也保留。
  该修复小、直接且合理，没有过滤诊断、改写输入或伪造返回码。
- `phase_4_rpm_diagnostics_final2/results.csv` 实际有 159 个 PASS，
  不是只看了 summary。

## MAJOR

### P4-A1：机械扫描无法证明其注释所声称的 RPM provenance，并可接受伪造/损坏的结果表

**位置**

- `tests/phase4/run_phase4_mechanical_scan.sh:121-159`
- `tests/phase4/run_phase4_mechanical_scan.sh:176-201`
- `docs/test_logs/phase_4_mechanical_scan_final3.log:159-222`
- `docs/test_logs/phase_4_mechanical_scan_final3.log:224-382`

**证据**

脚本 `:121-122` 声称“RPM 本身和每个下游断言必须来自成功 GBS 结果”，但：

1. `:131-136` 只数 hash 日志的 23 个文本行并匹配一个硬编码 clang hash，
   不对当前 RPM 执行 `sha256sum -c`，也不要求日志中 23 个路径存在。
2. `:137-140` 只查历史 `ldd/--version` 文本，不比较 RPM payload file digest
   与 extracted `clang-21`、libclang-cpp、libLLVM。
3. `:142-159` 只查 final2 日志中的 PASS marker 和 `COMMAND=` 行数。新增 replay
   runner 使原始证据明显改善，但机械 gate 仍不验证命令中 RPM root、wrapper
   SHA、输出中的 machine/symbol，亦不实际运行该轻量 runner。
4. `:176-182` 对每个 resident CSV 只查“行数正确且没有小写 `,fail,`”。
   `error`、`FAIL`、空状态、重复 ID 乃至 44 行任意文字都会通过；它也不检查
   `commands.log`，所以把全部 Clang 命令换回 developer compiler仍可绿。
5. `:187-195` 只相信手写 summary 的三个 marker，不从
   `results.csv` 重算 159/159；`:196-201` 只确认旧 summary 里有 4 和当前
   wrapper 文本含一个参数形状。

最新 `final3` 的 `TOTAL_FAILURES=0` 只是上述弱谓词全为真。人工审查时当前实物
确实正确，不能把这理解成有人已经伪造；问题在于该 gate 对未来篡改/缺件不能
报错，与 benchmark prompt 的 R13“每条断言实际执行并保留原始输出”以及脚本
自己的 provenance 注释不相称。

**可复现步骤（只在临时目录，勿改工作区证据）**

以下最小反例复现 resident 谓词的假绿；44 行状态全部为 `error`，脚本使用的
两个条件仍返回 0：

```bash
phase4_probe_dir=$(mktemp -d)
phase4_probe_csv="$phase4_probe_dir/address_matrix.csv"
printf 'id,status,detail\n' >"$phase4_probe_csv"
for i in $(seq 1 44); do
  printf '%s,error,forged\n' "$i" >>"$phase4_probe_csv"
done
bash -c '[[ $(($(wc -l <"$1") - 1)) -eq 44 ]] && ! rg -q ",fail," "$1"' \
  _ "$phase4_probe_csv"
printf 'exit=%s\n' "$?"
```

预期输出是 `exit=0`。

RPM 假绿无需运行破坏性步骤即可由源码直接确认：把
`phase_4_gbs_x86_64_rpm_sha256.log` 复制到临时文件后，删除/改名日志所指的
RPM 路径并不会改变 `:131-136` 两个谓词的结果，因为命令从未打开 RPM。

**影响**

这是 Phase 4 的核心出口——RPM 编译器来源与全套常驻断言——的证据门禁缺陷。
在修复前，机械 `TOTAL_FAILURES=0` 不能排除 developer-tree 编译器、缺失 RPM、
错误 extracted payload 或被替换 CSV，因此定为 MAJOR 并阻断 GO。

**建议闭环**

1. 对现存 23 个产物执行实际 `sha256sum -c`，并验证恰为 22 binary + 1 SRPM。
2. 用 `rpm -qp --dump` 将 clang-21、libclang-cpp、libLLVM payload digest
   与 extracted 文件 SHA-256 逐项比较；验证 wrapper 的两个 `exec` 目标。
3. 记录并核对 RPM、extracted compiler、wrapper、runner 的 SHA-256；resident
   终态是在 wrapper 修改前运行的，建议用当前 wrapper 串行重放到新目录
   （历史实测 26 秒、runner 无并行），避免靠可变路径追溯旧脚本内容。
4. 从 CSV 重算：精确 header、唯一 ID、允许状态集合（通常 `pass`，明确的 4
   个 cell 才允许 `record`）、精确合计 284；从 `results.csv` 重算诊断
   159/159；扫描 `commands.log`，确保每个 Clang invocation 都是指定 wrapper，
   且无 developer-tree clang。
5. 对 help/dual replay 日志至少核对 6 条命令的 RPM root/target、实际 clang
   SHA、Machine 和 `FUNC WEAK HIDDEN`；最好同时让 runner/门禁检查 COMDAT。

## MINOR

### P4-A2：终态 diagnostics 缺少顶层 RPM root 命令，且 wrapper 是可变路径

**位置**

- `docs/test_logs/phase_4_rpm_diagnostics_final_console.log:1-6`
- `docs/test_logs/phase_4_rpm_diagnostics_final2_console.log:1-3`
- `tests/phase4/rpm-clang-wrapper.sh:4-24`

失败首轮 console 记录了完整 `RPM_CLANG_ROOT=... CLANG=wrapper ...`；成功终态
console 只有三个 summary 行。终态 `commands.log` 的 67 条编译命令都指向
wrapper，另 1 条是 `readelf`，但 inherited `RPM_CLANG_ROOT` 不在
commands/assertion trace 中。wrapper 的 mtime 是 15:31:26，resident 结束于
15:28:08，故当前 wrapper 也不是 resident 执行时文件的不可变证明。

这不否定 159 项实际执行，也不否定修复正确，只是 provenance 留痕不完整。
在 P4-A1 建议的轻量重放中记录顶层命令和脚本 SHA 即可关闭。

### P4-A3：双目标新 runner 未把 COMDAT 断言持久化

**位置**

- `tests/phase4/run_rpm_help_and_dual_target.sh:46-52`
- `tests/phase4/run_rpm_help_and_dual_target.sh:58-64`
- `docs/test_logs/phase_4_rpm_help_and_dual_target_final2.log:10-17`

runner 仅执行 `llvm-readelf -h -s`，所以检查并持久化了 Machine 与
`FUNC WEAK HIDDEN`，没有 `--section-groups`/`-g`。当前两个对象经本审查只读
检查都确有 `[f.c99if]` COMDAT，故不是产品失败；但对象位于禁止上传的 ignored
目录，交付后这部分只能靠叙述。将 `--section-groups` 加入 replay，并要求
`COMDAT group ... [f.c99if]`，可补齐 fallback 的完整结构证据。

### P4-A4：资源状态记录可信，但“根因仍是 Phase 3”超出了证据

**位置**

- `docs/test_logs/phase_4_resource_control_after_user_interrupt.log:3-15`
- `docs/dev_memory/phase_4.md:131-148`
- `docs/test_logs/phase_4_gbs_x86_64_build.log:1,17066-17068`

快照能证明检查当时：可用内存约 19 GiB、无 build process、CPU 约 98% idle，
三次 vmstat 没有持续 swap-in/out；停止后续重任务、改成串行最多 2 workers、
低于 8 GiB 或持续换页停止，是合理控制。

它不能证明 `:15` 的唯一历史根因。时间线是：

- Phase 3 被中断的 `-j20` 日志 mtime 约 12:03；
- Phase 3 低资源终态约 13:12；
- Phase 4 GBS 从 14:11 到 15:23 连续运行 4326 秒、`ninja -j4`；
- 用户中断后的资源快照在 15:35，swap 为 3.9/4.0 GiB。

已有证据说明 Phase 3 曾制造 3.7 GiB swap 残留，但 `nice`/`ionice` 不限制
内存，紧接着的 72 分钟 LLVM `-j4` 也可能加重桌面换出。单次事后快照无法在
两者间归因。建议把文字改为“Phase 3 是已证首次压力源；本次卡顿根因未能从
事后快照唯一确定，Phase 4 GBS 是可能贡献者”，并在今后重任务开始前及运行中
周期记录 MemAvailable/PSI/swap；条件允许时用 cgroup/systemd memory 限额，
而不只依赖优先级和 worker 数。

## 最终判定

**NO-GO。**

当前产品/RPM 实物的人工核验结果倾向正确：GBS build、23 个哈希、payload 到
extracted runtime、driver/cc1 help、ARM/AArch64 weak hidden COMDAT、
resident CSV、诊断 wrapper 修复均未发现语义失败。但 P4-A1 使自动终态门禁
可在核心 provenance/结果损坏时假绿，属于必须闭环的 MAJOR。修复机械校验并用
当前 wrapper 轻量重放、由本原发现方复审后，可重新评估 GO；无需重跑 GBS。

---

# P4-A1/A2/A3/A4 修复后原发现方复审

## 本轮 PROMPT 原文

> 请作为 P4-A1/A2/A3/A4 原发现方做修复后复审，只读，除把本轮完整 prompt+原始反馈追加到 docs/review/raw/phase_4_adversarial_review.md 外不得修改其他文件，不运行 GBS/LLVM 重任务。请实际检查：1) tests/phase4/run_rpm_provenance_check.sh 与 phase_4_rpm_provenance_review_fix.log 是否实际 sha256sum 23 个文件、22+1计数、rpm payload digest→extracted clang/libclang/libLLVM 三项 compare、wrapper exec与脚本SHA；2) 当前 wrapper 串行重放 phase_4_rpm_resident_review_fix（284，console含RPM/wrapper/runner SHA，commands 700/331）与 phase_4_rpm_diagnostics_review_fix（159，console顶层命令和SHA，commands 67）；3) run_rpm_help_and_dual_target.sh 与 phase_4_rpm_help_and_dual_target_review_fix.log 的 ARM/AArch64 Machine、WEAK HIDDEN、COMDAT及8条命令；4) tests/phase4/run_phase4_mechanical_scan.sh 与 phase_4_mechanical_scan_review_fix2.log 是否关闭伪造CSV/缺RPM/开发树clang假绿，TOTAL_FAILURES=0；5) phase_4_resource_attribution_review_fix.log 与 dev_memory 是否不再唯一归因。逐项给 P4-A1..A4 RESOLVED/OPEN，分级和最终 GO/NO-GO。若仍有 BLOCKER/MAJOR请给最小复现。

## 复审约束与方法

本轮未运行 GBS、LLVM build、resident 或 diagnostics，也未修改其他文件。
执行的复核仅包括读取脚本/原始日志/CSV，以及只读的 `sha256sum -c`、
`rpm -qp --dump`、`llvm-readelf`、`file`、`rg`、`awk`、`stat` 和系统状态
查询。本节是原发现方完整反馈。

## P4-A1：RESOLVED

原问题：机械门禁不打开 RPM 实物，只读 PASS marker；CSV 只排除小写
`,fail,`，可被 `error` 状态骗过；当前 wrapper 与旧重放未绑定。

### RPM 实物与 extracted payload

- `tests/phase4/run_rpm_provenance_check.sh:38-43` 从 hash log 取 23 个条目，
  检查 23 个唯一路径、22 个 `/RPMS/`、1 个 `/SRPMS/`，随后从 workspace
  根对全部条目实际执行 `sha256sum -c --quiet`。
- 同脚本 `:48-50` 又独立检查 RPM repo 当前恰有 22 个 binary RPM 和 1 个
  SRPM，缺任一文件都会失败。
- 同脚本 `:16-31,52-57` 用 `rpm -qp --dump` 取得 payload digest，并把
  `/usr/bin/clang-21`、`/usr/lib64/libclang-cpp.so.21.1`、
  `/usr/lib64/libLLVM.so.21.1` 与 extracted 文件实际 SHA-256 比较。
- 同脚本 `:59-60` 要求 wrapper 恰有两条
  `exec "$RPM_CLANG_ROOT/usr/bin/clang"`，并拒绝 developer-tree 或直接
  system clang fallback；`:63-69` 记录 RPM 及四个 runner/wrapper SHA。
- `docs/test_logs/phase_4_rpm_provenance_review_fix.log:5-26` 持久化了上述结果。
  本复审再次独立执行 23 行 `sha256sum -c --quiet`，全部通过，实际 repo
  仍为 22+1。
- 本复审再次查询 RPM payload 与 extracted 实物，三组摘要分别一致：
  - clang-21：
    `bfacd9dca08bab6adf444fd63c8af1af381af693a10c46fd2f0f1e3ccf3d46b1`
  - libclang-cpp：
    `d0b1f512ce8e52c0138d310874d2889a523ac6fea7bb9212419537d0b960d076`
  - libLLVM：
    `1bc6eb039b9520c30281fa96957d1eea34cc962213b5f3551d5556172caa3e0c`

### 当前 wrapper 的 resident/diagnostics 重放

- `docs/test_logs/phase_4_rpm_resident_review_fix_console.log:1-4` 记录完整
  RPM root、target、wrapper、RPM LLVM tools、串行 `timeout 300` 命令，以及
  RPM clang、wrapper、runner SHA；`:5-20` 是 13 表、exit 0、24 秒。
- 当前实物 SHA 与 console 完全相同：
  wrapper =
  `3cf6abcaa795ae697b1061bdd9b8c7f315b56154f9d35a9cd925feb5c9d8b879`，
  resident runner =
  `4d87cf0af9fa3f2d401e5ce17b3a978da62d69869e536f19d891b3ae9ed56c6f`。
- 对新 resident 原始 CSV 重算得到 284 行：280 `pass`、仅
  `targeted_matrix` 的 4 个指定 cell 为 `record`、0 个非法状态。原始
  `commands.log` 恰为 700 行，其中 331 行 wrapper、276 行 `gcc_r6`、
  4 行 RPM `llvm-ar`；没有 developer-tree/system clang。
- `docs/test_logs/phase_4_rpm_diagnostics_review_fix_console.log:1-4` 同样记录
  顶层 RPM 命令和三个 SHA；`:5-9` 为 159/159、exit 0、2 秒。
- diagnostics runner 当前 SHA =
  `82864d83435f92ceb4ba8a1d01448f198aa7e9794140277cb246b6f9dccb8498`，
  与 console 相同。对 `results.csv` 重算为 159 个唯一名称且全部 `PASS`；
  68 条 commands 中 67 条是 RPM wrapper，另 1 条是 `readelf`，没有
  developer-tree/system clang。

### 强化后的机械门禁

- `tests/phase4/run_phase4_mechanical_scan.sh:152-155` 现场执行 provenance
  runner，而非只读取它的 PASS log；缺 RPM、hash 不符、payload/root 不一致
  都会直接失败。
- `:192` 通过临时目录现场重放 help/双目标 runner；`live_help_replay`
  在 `:28-37` 仅清理自己由 `mktemp` 创建并核对前缀的目录。
- `:209-247` 对每表检查精确 header、精确行数、非空唯一 ID、严格状态集合；
  `targeted_matrix` 只允许四个点名 cell 为 `record`，其余必须 `pass`。
  原报告中“44 行 `error` 仍返回 0”的最小反例现在会在
  `table-all-status-pass` 处失败。
- `:248-280` 重算总数 284，要求 commands 恰为 700、wrapper 恰为 331，
  拒绝 developer/system clang，并把当前 wrapper、runner、RPM clang SHA
  与新 console 绑定。
- `:285-331` 从 diagnostics `results.csv` 重算精确 159 个唯一 PASS，
  检查 67 个 wrapper invocation、无 developer/system clang、summary 一致、
  三个 SHA 和顶层 RPM root 命令。
- `docs/test_logs/phase_4_mechanical_scan_review_fix2.log:185-213` 可见 live
  provenance runner 的真实输出，`:271-298` 可见现场 help/双目标重放；
  全日志有 123 个 `CATEGORY`、123 个 `RESULT=PASS`、0 个 FAIL，
  `:670` 为 `TOTAL_FAILURES=0`。

该修复关闭了原报告给出的伪造状态 CSV、缺 RPM、切换 developer-tree clang
三条实际攻击路径。文件系统持有者仍可协同伪造脚本、所有日志和所有 SHA，
但没有外部签名/远程 attestation 的本地门禁都无法抵御该模型；这不属于原
P4-A1 的可操作假绿范围。

**状态：P4-A1 RESOLVED。原 MAJOR 关闭。**

## P4-A2：RESOLVED

原问题是成功 diagnostics console 没有顶层 RPM root，且 resident 运行早于
当前 wrapper 修改，无法把可变 wrapper 字节与结果绑定。

- 新 resident 重放发生在当前 wrapper 固定后，console
  `phase_4_rpm_resident_review_fix_console.log:1-4` 同时记录完整命令和
  RPM clang/wrapper/runner SHA；原始结果重算为 284、commands 为 700/331。
- 新 diagnostics console
  `phase_4_rpm_diagnostics_review_fix_console.log:1-4` 同样记录顶层命令和
  三个 SHA；原始结果重算为 159 个唯一 PASS、commands 为 67 个 wrapper。
- 机械门禁在 `run_phase4_mechanical_scan.sh:264-280,312-331` 将这些 SHA
  与当前文件重新比较，并检查 diagnostics 顶层 RPM root 命令。

**状态：P4-A2 RESOLVED。原 MINOR 关闭。**

## P4-A3：RESOLVED

原问题是 dual-target runner 只保留 `-h -s`，没有持久化 COMDAT group。

- `tests/phase4/run_rpm_help_and_dual_target.sh:53-58,70-75` 现在对 ARM 和
  AArch64 分别记录并执行 `llvm-readelf --section-groups`，要求
  `[f.c99if]` COMDAT，并输出明确 PASS。
- `docs/test_logs/phase_4_rpm_help_and_dual_target_review_fix.log:3-24` 有精确
  8 条命令：2 help、2 compile、2 symbol/header readelf、2 group readelf；
  包含 ARM/AArch64 Machine、两条 `FUNC WEAK HIDDEN f.c99if` 和两条 COMDAT。
- 对 ignored work 目录中的两个对象再次直接 `file`/`llvm-readelf`，实际
  Machine、WEAK HIDDEN 与 COMDAT 均与日志一致。
- 机械门禁 `run_phase4_mechanical_scan.sh:173-192` 不仅检查持久化日志中的
  8 命令/语义，还在临时目录现场重放当前 runner。

**状态：P4-A3 RESOLVED。原 MINOR 关闭。**

## P4-A4：RESOLVED

原问题是单次事后资源快照无法证明 Phase 3 是本次卡顿的唯一根因。

- `docs/test_logs/phase_4_resource_attribution_review_fix.log:3` 明确写为
  `UNIQUE_ROOT_CAUSE=UNDETERMINED_FROM_POST_HOC_SNAPSHOT`。
- `:4-6` 区分“Phase 3 是首次已证压力源”和“Phase 4 4326 秒 `ninja -j4`
  是可能附加贡献者”，并明确 nice/ionice 不限制内存。
- `:7-16` 记录纠正时仍无 build process，并保持“不再跑 LLVM/GBS、未来重任务
  串行最多 2 workers、低于 8 GiB 或持续换页停止”的控制。
- `docs/dev_memory/phase_4.md:166-186` 已采用同一口径，明确“事后单次快照
  无法唯一归因”，没有继续把 Phase 3 写成本次事故的唯一根因。
- 历史 `phase_4_resource_control_after_user_interrupt.log` 被保留，其中
  `HISTORICAL_CAUSE` 记录 Phase 3 已证历史压力，而 corrected log/dev_memory
  明确补上限制和可能贡献者；保留历史不构成当前结论冲突。

**状态：P4-A4 RESOLVED。原 MINOR 关闭。**

## 修复后分级与最终判定

- BLOCKER：0
- MAJOR：0（P4-A1 已关闭）
- MINOR：0（P4-A2、P4-A3、P4-A4 已关闭）
- 新发现：0

**最终结论：GO。**

本原发现方确认：无需重跑 GBS；当前 RPM 实物到 extracted runtime 的来源链、
当前 wrapper 的 284/159 串行重放、双目标 help/Machine/WEAK HIDDEN/COMDAT、
结构化 CSV/commands 防假绿门禁和资源归因均已形成可复核闭环。
