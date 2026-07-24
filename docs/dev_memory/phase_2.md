# Phase 2 开发记忆：诊断三件套与 PCH 守卫

状态：完成。最终专项 159/159、resident 284/284、机械扫描、R6 clean
apply、12 文件源码字节比对和最终增量构建均通过；规格与对抗最终复审 GO。
交付 gate 确认原机械扫描 MAJOR 与第一次 manifest 哈希 MAJOR 均已关闭；
终端 gate 追加造成的递归哈希将在本轮最后重生 manifest 后以 evidence commit
收口。

## 恢复上下文

Phase 2 对应 `m1-workorder-v2.md` PR-2，依赖已完成的 Phase 1。冻结目标：

1. `-Wc99-inline-static` 在 TU 末按最终 R5 状态诊断 R6/R7b mutable 与
   R7a immutable/transitive risk；
2. R8/R9 只退出 fallback，不解除 static-state 诊断；
3. D2：mutable 可由 `-Werror=c99-inline-static` 升为 error，R7a 始终
   warning，`-Wno-error=` 是包级逃生；
4. `-fc99-inline-fallback` 与 C PCH 生成或消费必须响亮失败；
5. C++ 下三选项在普通源、PCH 与 direct AST 路径都静默 no-op；
6. 每阶段仍须完整重跑附件 A §5 的 284 项常驻矩阵。

## 最终实现

### TU-final 分类

`clang/lib/Sema/Sema.cpp` 在 `ActOnEndOfTranslationUnit()` 调用
`diagnoseC99InlineStaticState`。候选复核使用最终 redecl/GVA：

- 仅 C99+，排除 `main`、GNU89 与任一 redecl 上的 `GNUInlineAttr`；
- 必须有合法 inline definition、external visibility，且最终 GVA 为
  `GVA_AvailableExternally`，因此 early/late extern 的 T3b 都不误报；
- function-local static/thread 且非 const 为 mutable；block-scope extern
  由 `isLocalVarDecl && !hasExternalStorage` 排除；
- internal-linkage mutable object 为 mutable；
- internal-linkage const object、internal function、字符串字面量为 R7a；
- 每候选每类最多一条，两类可叠加；R8/R9 不参与诊断退出。

两条正式 Sema 诊断共享公开 `C99InlineStatic` group，默认关闭，位置为函数
定义名。R7a 文案含 `transitive state-binding risk`。

### D2 选择性严重度

初版让两个诊断直接使用同一 group 的默认 mapping，导致显式
`-Werror=c99-inline-static` 把 R7a 也升级为 error。冻结 D2 与单组默认语义
的张力记录在 `docs/design_changes/conflict_log.md` C-004。

第一次修复试图在 TU 结束时对定义位置调用 `setSeverity(..., Warning, Loc)`。
规格复审构造“候选定义之后再出现 pragma”的输入后，在 assert build 触发
“diagnostic state transitions added out of order”断言；release build 也会
形成未排序状态，不能保留。失败方案和反例记入 conflict log C-004。

最终方案不新增公开选项，也不修改历史诊断状态：

- `DiagnosticBuilder::setWarningOnly()` 给本次发射设置内部标志；
- `DiagnosticsEngine::EmitDiagnostic` 只把该次已启用的 Error/Fatal 钳制为
  Warning，Ignored 仍保持不发射；
- Sema 对 R7a 使用正式 diagnostic ID 后调用该 API；mutable 不调用。

这样：

- mutable 对显式/global/pragma error 仍为 error；
- static const、string literal、internal function 对三种 error mapping
  都仍为 warning；
- `-Wno-error=c99-inline-static` 对 mutable 保持通常逃生语义；
- pragma push/pop 仍按定义位置生效，且不会发生状态顺序断言。

### PCH

正式 frontend error 覆盖 C 模式：

- `GeneratePCH`；
- `ImplicitPCHInclude`；
- `ChainedIncludes`；
- precompiled AST/PCH 作为主输入（普通和 replay 分支）。

direct AST 输入的特殊难点是 assert build 默认执行 CC1 参数 round-trip。
只在 `ParseLangArgs` 的 precompiled 分支保留 flag 不够，因为
`GenerateLangArgs` 的早退又会把它丢掉。最终 parse 与 generate 两侧都显式
保留 `-fc99-inline-fallback`，再由 `FrontendAction` 读取 PCH 内实际语言：
C loud error，C++ 继续。

`LangOptions.def` 把该位标记为 `Benign`，避免 C++ PCH 生成/消费两侧 flag
不对称时触发 LangOpts mismatch。C++ 三选项同开、plain→options、
options→plain、direct AST 均成功且 stderr 为空。

## 实际验证

### 构建

- 初始正式重建：`phase_2_build.log`，850 actions，exit 0。
- review 修复增量：`phase_2_build_after_review1.log` 至
  `phase_2_build_after_review5.log`，均 exit 0。
- `LangOptions.def` 变化触发 789 actions 完整增量重编译。
- 最终自包含证据：`phase_2_final_build_provenance_final2.log`，记录完整
  命令、patch、两个 runner、12 个相关源文件与 clang SHA；
  `ninja: no work to do`，exit 0。

最终 clang SHA-256：
`2e27ae5868177e9654bdbc167efabb09f4129f96a39ab283d77142153708bb22`。

### Phase 2 专项

runner：`tests/diagnostics/run_phase2_diagnostics.sh`。

失败历史全部保留：

- final1：56/70，断言正则转义错误及 PCH fixture 重定义；
- final2：69/70，readelf 同时匹配 section 与 symbol；
- final3：70/70；
- final4：115/117，真实暴露 direct AST flag 被 CC1 round-trip 丢失；
- final5：120/120；
- final6：123/124，`-cc1` 不接受负选项的无效测试假设；
- final7：140/140，0 FAIL；
- final8：155/159；新宏 fixture 把预处理续行符误写成两个反斜杠，4 个相关
  断言真实失败；
- final9：**159/159，0 FAIL**；只修正上述 fixture，产品源码未变化。

final9 固化覆盖：

- mutable local/thread、block extern、file-static redecl；
- local const negative 与 file-static const array/typedef const positive；
- static const、string、internal function 的 D2 显式/global/pragma error；
- 同函数两类、多函数计数、unreferenced、R8/R9；
- 完整函数宏跨 header 的精确文件/行/列，pragma push/pop 对 warned 与
  ignored 函数分别精确计数；
- GNU inline attribute redecl 顺序、late extern、C++/GNU89/C23；
- C PCH generate/include/chain/direct AST loud error及无残留；
- C++ PCH 两侧选项对称/交叉、direct AST no-op；
- R8+R9 同命令 static warning 与有序 `used,address-taken` exclusion；
- R8/R9 场景除目标告警外无额外 fallback 诊断，且总数精确；
- 三个“候选定义前后存在 pragma 状态变化”的 D2 crash 回归；
- 纯 `-Wc99-inline-static` 对象与基线 `cmp -s`；
- `-f`+`-W` 的 weak hidden `.c99if` ELF 符号。

原始命令、stdout/stderr、返回码、计数、文件断言和 shell trace 均在
`docs/test_logs/phase_2_diagnostics_final9/`。

### 不可裁剪 resident 与机械扫描

`tests/resident/run_phase_matrix.sh docs/test_logs/phase_2_resident_final2`：

- 地址 44、VLA 48、warning 76、Release 12、记录格 4；
- extra 25、T16c 4、parity 6、GNU 6、attribute 32、targeted 16、
  reason 6、T21 5；
- 合计 **284/284，0 FAIL**。

`phase_2_mechanical_scan_final2.log` 把扫描范围扩到
`Diagnostic.h`、`Diagnostic.cpp`、`CompilerInvocation.cpp`、
`FrontendAction.cpp`、`Sema.cpp`，核对全部 13 张表、Phase 2 章节、PCH
四路径、warning-only 单次发射 hook 与 159 项专项；`TOTAL_FAILURES=0`。
`phase_2_llvm_diff_check_final2.log` exit 0。

### Patch

`patches/Codex-clang-phase2.patch` 为真正 R6→最终 Phase 2 的累积增量：

```text
a46325436fa499999e4ca9f2bbd400eab27f00f539c3a99e3d33b81163f0af62
```

`phase_2_patch_clean_apply_final2.log` 在两个独立 worktree 中执行：

```text
original 157ff194...
  + clang-c99-inline-fallback-r5-full.patch
  + clang-c99-inline-fallback-r5-to-r6.patch
  + git apply --check Codex-clang-phase2.patch
  + git apply
  + git diff --check
```

补丁自身改 11 个 R6 后文件；同时对含 R6 既有 Driver 传参的 12 个相关文件
与开发树逐一 `cmp`，全部 PASS。旧 SHA `860fc...`、`b83c...` 与旧
clean-apply 日志只证明各自 review 前快照，均保留但已由 final2 取代。

## Subagent 策略与闭环

初始实现后并行复用三名只读独立代理：

1. 规格/代码：攻击 D2、TU-final/R5、R6/R7、PCH 路径；
2. 测试/对抗：攻击假绿、类型边界、pragma/header、PCH 交叉组合；
3. 交付/证据：攻击 R13、真正 R6 clean apply、机械扫描、禁传和 Git。

选择并行是因为三类失败相互独立，且可交叉验证。初审发现：

- `[BLOCKER]` R7a 被 `-Werror=` 错升；
- `[MAJOR]` block-scope extern 误报；
- `[MAJOR]` direct AST 与 chain PCH 旁路；
- `[MAJOR]` C++ PCH 非 no-op；
- `[MAJOR]` 机械扫描仍是 Phase 1 范围；
- `[BLOCKER/MAJOR]` 修复后旧 patch、测试、resident 证据已过时；
- 若干永久测试覆盖缺口。

上述实现和证据问题均已修复。随后让原发现方基于最终源码、159/159、
284/284 与新 patch 做修复后复审；规格与对抗代理最终均裁定 GO、零开放
BLOCKER/MAJOR/MINOR。交付 gate 明确确认原机械扫描 MAJOR 已 RESOLVED，
并两次拦住真实的 manifest 终态/递归哈希问题。最后一次 gate 报告自身会改变
被审 raw，所以按照代理给出的关闭条件，在终端追加之后重生一次 manifest 并
全量校验，不再递归启动会改写 raw 的 gate。prompt 与原始输出逐字归档在
`docs/review/raw/`，并机械拼入 `docs/review/phase_2_review_result.md`。

## 走过的弯路与决策

1. final1/final2 是测试实现错误，没有删除失败记录。
2. 曾把 Phase 1 的 R6 增量 patch 错试到 original；失败原文保存在
   `phase_2_phase1_patch_baseline_probe.log`，真正 R6 复测证明 patch 正确。
3. 第一版 PCH 只看 Generate/Implicit；规格复审找出 chain/direct 旁路。
4. direct AST 的 parse-side 修复在 assert build 仍失效；final4 把问题
   物理暴露，最终补齐 generate-side round-trip。
5. C++ PCH 同选项两侧通过不足以证明 no-op；补做并永久固化双向交叉。
6. final6 加入 direct `-cc1 -fno-...`，但负选项不是 CC1 接口，测试得到
   unknown argument。保留失败，删除无效假设；driver `-fno-` 消费仍覆盖。
7. Patch 从 R6 而非 original 生成，因此 R6 已含且未变化的
   `Driver/ToolChains/Clang.cpp` 不出现在 patch name list，但被 12 文件
   byte compare 覆盖。
8. 第一版 D2 修复用 `setSeverity` 在 TU 结束回写历史位置；复审用 pragma
   顺序反例将其打成 BLOCKER。最终改为 per-emission warning-only cap，并把
   三个反例永久纳入 runner。
9. final8 的新增宏测试把单个续行符写成两个，导致真实预处理错误；没有删除
   失败证据，final9 只修夹具后通过。

## 环境与交付

- Phase 2 无 `[ENV_BLOCKED]`。
- `.gitignore` 新增 `*.pch`；`.o` 等 runner 二进制均不上传。
- `gbs.conf`、`gbs_llvm.conf` 是未跟踪输入，继续使用显式 staging 白名单。
- 首个 commit `49f91d9`，message 为
  `[Phase 2] implement static diagnostics and PCH guard`；
  `checkpoint/phase_2` 已创建。
- 指定 GitHub SSH remote 再次拒绝 deploy key；分支与 tag push 均 exit
  128，`[PR_WORKFLOW_ISSUE]` 原文保存在 `phase_2_push.log`。本地 Git 收口
  继续，最终证据 commit 后还会再试一次。
