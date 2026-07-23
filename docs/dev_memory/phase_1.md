# Phase 1 开发记忆：codegen 核心

状态：完成。实现、本地回归、R6 双侧 GBS RPM、独立审查、
commit/tag/push 尝试均已闭环；最终审查结论为 GO，未留
BLOCKER、MAJOR 或 MINOR。

## 启动理解

Phase 1 以 R6 Clang 为源码基线，范围是正式化
`-fc99-inline-fallback`、补齐 R0–R9 分类与 Release 末端改写，并让
R7 修复成为可重放的工程增量。GCC 只作为 R6 对照编译器，不开发 M4。

已先 `git apply --check` 并应用冻结
`clang-c99-inline-fallback-r6-to-r7.patch`，随后继续工程化：

- `-f[no-]c99-inline-fallback` 在 C++ 中也可解析，但 CodeGen 静默 no-op。
- GNU89 inline 模式若 TU 确有 plain-inline 形态，发一条 no-op note。
- 碰撞错误改为正式 TableGen 诊断，不使用运行时自造 diagnostic ID。
- 提前注册 `-Wc99-inline-static` 的空诊断组，使三项公开选项从 Phase 1
  起在 C++ 中均可解析且静默；实际静态状态诊断仍严格留在 Phase 2。
- GNU89 的独立 note 需要显式保存/恢复 `DiagnosticsEngine` 的
  “上一条诊断是否忽略”状态；否则 Clang 会把没有前导 warning/error 的
  standalone note 抑制掉。这里使用公开 API，且只在 Release 末端短暂切换。

## 实际验证

本机完成 Release+assertions Clang/LLD 构建；另外为了让 T16/T16c 真正跑双
编译器，又从 R6 GCC 源码构建了 host-native `xgcc`。环境最初缺
MPFR/MPC 开发头和 flex/bison/m4：

- 先用 `apt-get download` 下载到 `/tmp` 并解包，不写系统目录；
- 前两次 GCC configure 分别因缺头文件、multiarch lib 路径错误失败；
- 用 `--with-*-include/--with-*-lib` 收敛配置；
- 首次 `all-gcc` 因缺 `gengtype-lex.cc` 失败，补齐 flex/bison/m4 后重跑成功。

可移植 runner：`tests/resident/run_phase_matrix.sh`。审查后从空目录执行的
最终证据是 `docs/test_logs/phase_1_resident_final4/`；`commands.log`
保留 700 行编译/链接/运行记录，`assertion_trace.log` 保留 28,021 行
shell xtrace（包括 `readelf`、`rg`、`awk`、`cmp` 等断言及返回路径）。
共 284 个矩阵单元，结果：

- 地址矩阵 44/44；
- VLA 矩阵 48/48；
- warning 矩阵 76/76；
- Release/metadata 12/12；
- 差异记录格 4/4；
- GCC↔Clang archive T16c 4/4；
- compiler-rt parity/体积 6/6；
- GNU-inline 6/6；
- 完整属性/T3b 32/32；
- targeted 分类/记录 16/16（含 R0/R4、constructor+address、
  always/noinline、alias 及 inline-main 双编译器差异）；
- 双编译器叠加原因 6/6；
- T21 本地产物 UND 差分与 517 个 ELF 静态盘点 5/5；
- 额外契约 25/25（pure `-W` 双编译器字节一致、C++ 三选项、
  GNU89 四 flagset、pragma mapping、retention 名称伪装、
  同一 CallBase callee+argument 双 use、C23/gnu23、collision、
  block-scope/T3c、fortify、原因集合顺序、三种 LTO 与符号盘点等）。

地址 44、VLA 48、warning 76 和记录格均使用冻结的真实 compiler/mixed/
LTO/flagset 轴，不以重复命令凑行数。Release 12 格检查精确定义数、
递归/互递归边、late candidate、annotation/coverage metadata、对象符号与
反汇编。普通 fallback 还检查 weak+hidden、COMDAT group 与 dynsym 隔离。
另用冻结 `scan_c99if_symbols.sh` 实扫宿主 `/usr/bin` 与
`/usr/lib/x86_64-linux-gnu`：考虑 6,614 个文件、识别 3,774 个 ELF、
`.c99if` 后缀碰撞 0、readelf 错误 0。该证据不冒充 Tizen 目标镜像扫描。

Phase 1 patch 从临时 R6 index 导出为
`patches/Codex-clang-phase1.patch`，SHA-256
`06e62b1c686bfb5caf764fa94c030dc65e5c4db041a21b9ec66af292563922e3`；
独立干净 worktree 依次应用 R5→R6 后，`git apply --check` 与
`git diff --check` 均通过。

## R6 GBS RPM 强制前置

冻结 `llvm-r6-gbs-packaging.patch` 的 source patch 内容不变；因当前
`llvm.spec` 已增加 MLGO Source1004，原上下文不能直接套用。自主选择在隔离
clone 中以小型适配 patch 插入 `Patch0` 与 `%patch0 -p1`，避免触碰主
`llvm/packaging` dirty 文件。随后实际完成：

- LLVM x86_64 host 工具包：GBS 3193 秒，1/1 package 成功，23 个
  RPM/SRPM；提取 `clang`、`libllvm` 与其 Tizen `libxml2` 运行依赖后，
  RPM Clang `--help` 显示选项，实编译得到 weak hidden
  `f.c99if` 与同名 COMDAT group。
- GCC armv7l：GBS 494 秒，1/1 package 成功，4 个 RPM/SRPM。
- GCC aarch64：GBS 509 秒，1/1 package 成功，4 个 RPM/SRPM。

LLVM spec 固定只开 6 个编译任务。为利用其余 CPU，同时又避免 30 GiB
内存环境 OOM，GCC 两次构建通过 RPM 宏把 `_smp_mflags` 限制为 `-j6`：
先与 LLVM 并行 armv7l，arm 完成后再在独立 buildroot 中并行 aarch64。
这只改变构建资源，不改变源码、目标或包语义。两个 GCC buildroot 的 110 个
离线依赖均逐项 SHA-256 通过。

原始证据：

- `phase_1_r6_gbs_build_final.log`、`phase_1_r6_gbs_llvm_build.log`、
  `phase_1_r6_gbs_llvm_rpm_sha256.log`
- `phase_1_r6_gbs_gcc_armv7l.log`、
  `phase_1_r6_gbs_gcc_armv7l_build.log` 与对应 RPM SHA 日志
- `phase_1_r6_gbs_gcc_aarch64.log`、
  `phase_1_r6_gbs_gcc_aarch64_build.log` 与对应 RPM SHA 日志
- `phase_1_r6_gbs_rpm_smoke_final.log`

第一次 RPM smoke 因只提取 clang/libllvm、缺 Tizen
`libxml2.so.16` 而失败；补提取包内离线依赖后重跑通过。两个日志均保留，
不把依赖装配失败伪装成编译器失败，也不删除弯路。

## Git 交付

- 源码/证据 commit：`84fa41d`，
  `[Phase 1] implement Clang C99 inline fallback core`。
- 本地 tag：`checkpoint/phase_1`。
- commit 后分别 push 分支与 tag；两次均由指定 GitHub 仓库返回
  `Permission ... denied to deploy key`，exit 128。原文位于
  `docs/test_logs/phase_1_push.log`，归类为 `[PR_WORKFLOW_ISSUE]`，
  不影响本地 DAG，但最终交付需由有权限身份重推。

## 最终独立审查

三路审查发现的问题均经修复、补测和复审关闭：

- spec/code 审查的 GNU89 note MAJOR 与 pragma mapping MINOR 已关闭；
- 对抗审查的伪造 retention 名称 BLOCKER、三项覆盖 MAJOR 与一项覆盖
  MINOR 已由 `phase_1_resident_final4` 关闭；
- 交付审查的 R6 双侧 GBS BLOCKER 以及 manifest/Git 两项 MAJOR 已由
  三次成功 GBS、RPM smoke、commit/tag/push 原始证据关闭。

最终交付核销结论为 **GO**，OPEN 严重度计数：
BLOCKER=0、MAJOR=0、MINOR=0。

## Review subagent 启动策略

Phase 1 实现和全量验证完成后并行启动 3 个 subagent：

1. **spec/code 审查**：逐条映射 R0–R9、逐 Use 直呼判据、Release 时序、
   linkage/visibility/comdat 与 C++/GNU89 行为，预期抓语义或挂点错误。
2. **测试/对抗审查**：攻击递归、同一 call 中 callee+argument 双 use、
   元数据 retention、地址逃逸、碰撞、未引用与优化体积，预期抓假阳性、
   假阴性和断言无效。
3. **交付/证据审查**：检查原始日志、manifest、patch clean-apply、
   禁传目录、commit/tag/push 证据，预期抓“代码正确但不可复现”问题。

选择并行是因为三类审查输入相同、结论相互独立；全部原始 prompt 与反馈会
原样写入 `docs/review/phase_1_review_result.md`。任一 BLOCKER/MAJOR 修复并
复测后才允许 Phase 2。

## 走过的弯路

- operation package 的 R6 packaging patch 不能应用到当前 `llvm/packaging`
  spec；这不是 sudo 限制，不能把它误记成仅权限问题。
- 系统没有 CMake/Ninja；Python venv 又因缺 `ensurepip` 失败。放弃要求 sudo
  的 apt 路径，改用 `pip --user --break-system-packages`，安装成功。
- 第一次 clean-apply 验证误在交付仓库而不是 `llvm` 源码仓库调用
  `git worktree add`，得到缺少 `clang/` 的预期失败；立即删除该临时
  worktree，改为 `git -C llvm worktree add` 后通过。失败日志保留，没有
  把它包装成环境问题。
