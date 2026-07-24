# Phase 3 独立测试/对抗审查

## Prompt

你是 Phase 3 独立测试/对抗审查代理。只做审查，不得修改 llvm/、tests/、patches/ 或其他产品/测试文件；唯一允许写入的文件是 `docs/review/raw/phase_3_adversarial_review.md`。请完整阅读 `docs/benchmark-full-autonomy-prompt.md`、附件 A §3/§5、工单 Phase 3/PR-3；逐条审查当前 6 个 Clang 原生 lit 文件、Phase 3 diagnostics/resident/mechanical logs、第一次和最终全量 check-clang 日志、5 个 lazy-deserialization 回归修复证据、inotify inventory/复跑日志。主动寻找假绿：verify prefix/expected-location 是否宽松，FileCheck 是否只匹配无关输出，RUN 组合是否遗漏 frozen R1-R13/D1-D2/PCH/C++/GNU89/优化/LTO，clean build 工具是否陈旧；验证 8 个 DirectoryWatcherTest 是否确实且仅是环境问题，不能把任何产品失败误标 ENV。按 BLOCKER/MAJOR/MINOR/NIT 分级，明确 GO/NO-GO 及必须补的测试。你必须用 apply_patch 自己创建 `docs/review/raw/phase_3_adversarial_review.md`，文件中先原样保存本条完整 prompt（`## Prompt`），再写未改写的原始反馈（`## Raw Feedback`）。最终聊天回复应与 Raw Feedback 一致。只认文件系统与原始日志。

## Raw Feedback

结论：**NO-GO**。未发现仍存活的产品失败被误标为环境问题；159/159 diagnostics、284/284 resident、原 5 个 lazy-deserialization 回归的 5/5 定向复测以及最终全量测试中非 DirectoryWatcher 部分都有可信原始证据。但当前原生 lit 套件存在三类 MAJOR 假绿/漏测，且当前累计 patch 已晚于 clean-apply 证据发生变化。在这些 MAJOR 闭环并重跑定向 lit 前，不能进入 Phase 4。

### [MAJOR] M1：PR-3 要求的 §5 常驻资产没有“全量落地”为 Clang 原生 lit

文件系统中的 6 个原生测试共 519 行、139 个带 `RUN:` 前缀的物理行，但按续行合并后只有约 58 条逻辑命令，其中还包含 `split-file`、`rm`、`cmp` 等准备/比较命令。当前原生 lit 中完全找不到 VLA/VM `sizeof`/`typeof`、GCC/Clang 记录格、真实 `_FORTIFY_SOURCE` header 集成、divergent body 的 non-LTO/ThinLTO/full-LTO、T16/T16c 混链/归档边界、44 格地址运行时恒等、76 格 warning 矩阵或叠加原因规范序的原生用例。`c99-inline-fallback-release.c` 也没有任何 LTO RUN，和 dev_memory 所称该原生文件覆盖 “LTO” 不符。

外部 `tests/resident/run_phase_matrix.sh` 确实补足了这些语义，并且本轮 13 张表 284/284 的原始命令、断言轨迹和 CSV 能互相印证；这证明当前产品在本环境通过矩阵，却不能证明工单明确要求的 “PR-3 lit 测试套件：spec §5 常驻资产全量落地” 已完成。该 resident runner 在 Phase 1 已提交，也没有被 6 个 Clang lit 测试调用；换一棵只应用 `Codex-clang-phase3.patch` 的 LLVM 树运行 `check-clang`，上述关键矩阵不会执行。

必须补：

1. 至少把 PR-3 点名的 P0 地址恒等、VLA 运行期/固定不求值行、记录格、annotate/coverage、真实 fortify、C23、C++、优化 parity、non/Thin/full LTO 和 T16c 负向分别变成可由 Clang lit 发现并执行的永久资产；若为控制单测耗时而由 lit 调用辅助脚本，脚本必须随 LLVM patch 交付且可在独立 build tree 运行，不能依赖 workspace 外围路径。
2. 给出 §5 行到具体 lit RUN/check-prefix 的映射；不能用“文件行数 ≥500”或“物理 RUN 行数 ≥130”代替语义映射。
3. 修正 dev_memory 中 515 行/138 RUN 及“release lit 覆盖 LTO”的失实计数/描述。

### [MAJOR] M2：CodeGen FileCheck 的负向断言作用域过窄，可让错误 `.c99if` 或旧原名在检查窗口外存活

多个 `*-NOT` 只约束“上一条正匹配到下一条正匹配”之间，而没有约束整个 IR：

- `c99-inline-fallback.c` 的 `ADDRESS-NOT: address_exit.c99if` 只检查到 `@materialized` 之前；错误 fallback 若在该 global 或 call 之后生成，测试仍可通过。
- 同文件的 `ATTR-NOT: c99if`、`REDECL-NOT: c99if`、`GNU89-NOT: pure.c99if`、`CXX-NOT: c99if` 都只覆盖首个正匹配之前；额外 fallback 放在后续定义/声明之后不会失败。
- `PURE-NOT` 只禁止一种 `define available_externally` 拼法，且位于后段；没有全局禁止残留 `@pure(` 引用/定义。
- `c99-inline-fallback-release.c` 的 `LATE-ADDRESS-NOT: c99if` 同样只检查到 `@late_pointer` 前；`RECURSIVE-NOT`、`MUTUAL-NOT`、`ANNOTATE-NOT`、`COVERAGE-NOT` 也没有覆盖正匹配前可能存在的旧原名定义/引用。

因此当前 6/6 只能证明期望片段存在，不能证明 exclusion/no-op 路径没有额外生成 fallback，也不能完整证明 Release 收尾无旧名复活。

必须补：对所有应“全局不存在”的前缀使用 `FileCheck --implicit-check-not=...`，或在输入首尾布置有界 `CHECK-NOT`；对纯 fallback 路径同时全局禁止未加 `.c99if` 的原函数定义、声明和 call（避免只禁止某一种 linkage 文本）。修复后至少做 mutation-style 自证：人为向检查输入尾部附加一个错误 `.c99if`/旧原名行，FileCheck 必须失败。

### [MAJOR] M3：lazy-deserialization 修复的关键“历史 DiagState”分支没有原生回归

产品修复新增 `DiagnosticsEngine::hasAnyNonIgnoredDiagnosticState`，其设计要点是：默认关闭的 warning 若只在文件中间被
`#pragma clang diagnostic warning "-Wc99-inline-static"` 启用、随后 pop，TU 末仍必须知道“历史上启用过”，否则会直接返回并漏诊断。

现有 `TEST_PRAGMA_ORDER` 的命令行使用 `-Werror=c99-inline-static`，目标 warning 从一开始就全局启用；其中 pragma 改的是无关的 `-Wunused-variable`。它无法区分“遍历所有历史 DiagState”和“只看当前/命令行状态”的错误实现。location 测试只覆盖全局启用后局部 ignore，PCH lazy 测试只覆盖始终默认关闭，也都没有命中该分支。

必须补：

1. 不带任何命令行 `-Wc99-inline-static`，在 pragma push/warning 与 pop 之间定义 mutable 和 immutable C99 inline，验证两者按 D2 分别发 error-capable/warning-only 诊断，pop 后定义不发。
2. 最好增加 PCH/lazy 组合：默认关闭且无目标 pragma 时不反序列化；历史上确实启用目标 warning 时不能因 lazy gate 漏掉应报诊断。
3. 覆盖 `-Wno-everything` 后 pragma 单独启用目标组，避免 gate 只按默认 severity 推断。

### [MAJOR] M4：当前 clean-apply/字节一致证据已经不对应当前树

`patches/Codex-clang-phase3.patch` 和 `phase_3_patch_clean_apply_final.log` 的时间分别为 13:18:13、13:18:23；当前 `clang/lib/Basic/Diagnostic.cpp` 与 `clang/lib/Sema/Sema.cpp` 的 mtime 为 13:23:22。实际 diff 显示后续是格式调整，但 P1/R13 只认字节实况，旧日志中的 18 文件 `cmp` 已不能证明当前树等于当前 patch。

必须补：所有 review 修复完成后重新导出累计 patch，在干净 R6 worktree 重新执行 `git apply --check`、实际 apply、`git diff --check` 和全文件 `cmp`；随后重跑受修改影响的原生 lit。不要仅更新 patch 哈希而复用旧 clean-apply 日志。

### [MINOR] m1：机械扫描的 lit 规模门禁会制造虚假覆盖感

`native-run-lines-at-least-130` 统计带 `RUN:` 的续行，139 个物理行实际约为 58 条逻辑命令；它与覆盖面没有单调关系。`full-suite-only-eight-directory-watcher-failures` 只数 8 行 DirectoryWatcher 名称，没有同时断言最终 `Failed: 8`、失败集合无其他名称及关键 5 个旧失败不在失败集合。原始最终日志人工核对是正确的，但机械 gate 本身不充分。

建议改为：统计逻辑 RUN、检查必需语义 token/映射表，并解析 `Failed Tests` 块后做集合相等比较；同时断言 summary 的 `Failed: 8`。

### [MINOR] m2：最终低资源全量日志缺少实际命令与退出码封套

`phase_3_check_clang_final_low_resource.log` 从 llvm-lit note 开始、以 8 failures summary 结束，没有记录启动命令、`nice`/`ionice`/`-j4` 参数或 `LLVM_LIT_EXIT=1`。dev_memory 的资源控制叙述合理，且日志中的 `4 workers` 与 47,751 总数能旁证，但 R13 证据最好把命令和退出码写入同一原始日志或不可变 companion log。

### [NIT] n1：当前 directed lit 日志略早于 release 测试的纯空白修复

`phase_3_lit_final9.log` 为 13:15:28，`c99-inline-fallback-release.c` 为 13:17:44；失败历史表明后者只是删除 EOF 多余空行，不改变测试语义。它不是产品风险，但下一轮修复 M1-M3 后应以当前文件重跑并让终态日志晚于全部测试文件。

### 通过项与 ENV 裁决

- Sema `-verify` 的 expected diagnostic 均贴在定义行，unexpected diagnostic 会导致 verify 失败；header/macro location 用例还精确检查文件、行、列及 macro expansion note。未发现 verify prefix 错绑或 expected-location 过宽。
- diagnostics 结果为 159/159；resident CSV 为 284 个语义单元零 fail，其中 targeted 的 4 行明确标为 frozen `record`，没有冒充 pass。命令日志与断言轨迹不是只写 summary。
- 第一次全量 `check-clang` 的 5 个产品失败有明确原文：三个 Index 报 `NestedVar1`/`TopVar was deserialized`，另有 Modules 与 PCH lazy AST 失败；修复后 5/5 定向通过，最终全量失败集合中也不再出现它们。未把这 5 项误标 ENV。
- 最终全量 47,751 项中失败项恰好是 8 个 `DirectoryWatcherTest`。所有失败都在第一次 `inotify_add_watch()` 返回 `ENOSPC`；独立 gtest 8/8 同因复现。inventory 记录 `max_user_watches=65536`，两个 VS Code 进程分别占 62,488 和 2,512 个 watch，仅两者已达 65,000；当前 patch/diff 没有触及 DirectoryWatcher。sudo 提升限制因需要密码失败并保留原文。因此 **PH3-E1 判为真实环境阻塞成立**，没有证据表明其中混有本功能的产品失败。
- 修复后的 clang、c-index-test、AllClangUnitTests 在最终定向/全量测试前已重建；在上述后续纯格式变化之前，没有发现陈旧二进制导致 5/5 或 47,751 结果失真。

放行条件：M1-M4 全部闭环，M2/M3 新增测试先做至少一次失败自证再在修复实现上通过，重新生成 clean-apply 证据，并用最多 4 workers 重跑 6 个（扩展后应更多）原生 lit。无需为已充分证明的 8 个 DirectoryWatcher 环境项再次跑全量 47,751；保留 `[ENV_BLOCKED] PH3-E1` 即可。

## 终态对抗复审 1

### Prompt

请作为原发现方进行 Phase 3 终态对抗复审，只读，不修改产品代码，不启动构建/全量测试。复验首轮发现：原生资产缺口、FileCheck 尾部假绿、历史 DiagState、stale patch/evidence。重点检查新 integration lit、--implicit-check-not、docs/test_logs/phase_3_filecheck_mutation.log 的两类注入必须失败、PCH -Werror=... -w lazy guard、docs/phase_3_spec_test_mapping.md 两层映射、7/7 + 5/5 + 159/159 + 284/284、mechanical final4、19 文件 clean apply 与补丁 SHA。尝试从现有文件证据找假绿或未闭环项，但不要运行重任务。把本次“复审 prompt + 原始反馈 + 每个旧 finding 的 RESOLVED/OPEN disposition + 最终 GO/NO-GO”原样追加到 docs/review/raw/phase_3_adversarial_review.md，并向主代理返回摘要。

### Raw Feedback

结论：**NO-GO**。首轮 M1、M3、M4 已闭环，M2 的主要修复和 mutation 自证有效，但仍有三个未加全窗口负向约束的入口，其中两个可直接形成 exclusion 路径假绿。需完成这个残余 MAJOR、重跑 7 个定向 lit 并再次生成 patch/clean-apply 证据后才能 GO。无需重跑 47,751 项全量 suite。

#### 首轮 finding disposition

| 首轮 finding | 终态裁定 | 复验证据 |
|---|---|---|
| **M1：PR-3 原生资产缺口** | **RESOLVED** | 新增 `CodeGen/c99-inline-fallback-integration.c`，自包含覆盖 VLA/VM 四形态、Clang 两条 record、真实 system fortify headers、4 TU P0 地址恒等运行、non/Thin/full LTO divergent、archive/LLD、原因顺序和碰撞。`docs/phase_3_spec_test_mapping.md` 明确区分可由 `check-clang` 发现的 Clang 原生层与保留 GCC/混链全排列的 resident 层，不再用物理行数冒充全矩阵。终态原生 7/7，resident 284/284。该两层安排避免让独立 LLVM build 强依赖外部 GCC，覆盖与可移植性取舍有清楚留痕。 |
| **M2：FileCheck 尾部假绿** | **OPEN / MAJOR（范围已显著缩小）** | core C11 和 release 的旧入口已改用 `--implicit-check-not`；`phase_3_filecheck_mutation.log` 的 address 尾部注入 `c99if`、pure 尾部注入 `declare @pure()` 均为非零，且 good 输入均为 0，`MUTATION_GATE=PASS`，这部分真实有效。但仍有三个遗漏，详见下节。 |
| **M3：历史 DiagState 未覆盖** | **RESOLVED** | `TEST_PRAGMA_HISTORY` 在无全局 `-W` 以及 `-Weverything -Wno-everything` 两个入口中，于 pragma warning/error 后 pop，仍在 TU 末准确命中；`TEST_WEVERYTHING` 单独覆盖全开。PCH lit 新增 `-Werror=c99-inline-static -w -error-on-deserialized-decl=pch_c_function`；实现也将 `IgnoreAllWarnings` 无条件置为 ignored，并限制 API 只接受内建 warning。相关源码在 `phase_3_build_after_review_fix1.log` 9/9 重建后，原生 7/7 和 lazy 历史回归 5/5 均通过。 |
| **M4：patch/clean-apply 证据陈旧** | **RESOLVED（若修复下述残余项则会再次失效，必须重生）** | 当前 patch 晚于全部 19 个相关源码/测试文件；SHA-256 为 `6ba7d3b0503779bb89fb73fea44bf9c41b81101ba326abe3167abf931ab67371`，58,490 bytes。`phase_3_patch_clean_apply_review_final.log` 记录 R6 sequence、clean apply PASS、19 文件 byte compare PASS；本次只读执行当前树的 reverse apply-check 也为 0，证明 patch 与当前树可逆一致。 |
| **m1：机械门禁制造虚假覆盖感** | **RESOLVED（保留一项非阻塞改进）** | `rg -h` 已改为 `rg --no-filename`；full-suite gate 现在同时断言失败列表总数=8、DirectoryWatcher=8、summary `Failed: 8`。final5 为 `TOTAL_FAILURES=0`，并新增当前 patch clean-apply、19 文件 byte compare、文件数和实时 SHA 四项交付 gate。物理 `RUN:` 行数门禁仍不是语义证明，但现在有两层 spec 映射和 VLA/fortify/LTO/archive/reason/collision 等独立 token gate，因此该计数仅为补充，不再承担覆盖结论。 |
| **m2：低资源全量日志缺命令/退出码封套** | **OPEN / MINOR（不阻塞 Phase 3）** | `phase_3_check_clang_final_low_resource.log` 仍只含 llvm-lit 输出，没有同文件命令行或 exit sidecar。47,751 总数、4 workers、失败集合和汇总可信，但 manifest/dev_memory 必须继续准确标明命令与非零终态，不能将其描述为全绿。为补这一证据不应再次冒险运行全量 suite。 |
| **n1：directed lit 日志早于测试字节** | **RESOLVED** | 当前 7 个测试文件最后 mtime 为 13:32:52，`phase_3_lit_review_fix_final1.log` 为 13:33:23，明确晚于全部测试文件并记录 7/7。 |

#### [MAJOR] M2-R1：三个新/遗留 FileCheck 入口仍可在窗口外假绿

1. core 的 C23 RUN（`c99-inline-fallback.c:22-24`）复用 `PURE` prefix，却是唯一没有 `--implicit-check-not='@pure('` 的 PURE 入口。若 C23 专属路径同时生成预期 `pure.c99if` 和尾部旧 `declare/call @pure()`，现有正匹配与局部 `PURE-NOT` 仍可通过。
2. integration 的 `ADDRESS-OBJECTS` pipeline 没有 `--implicit-check-not=f.c99if`。`ADDRESS-OBJECTS-NOT` 只从第二个 `U f` 匹配之后生效；两个对象拼接输出时，第一个对象中位于第二个 `U f` 之前的错误 `f.c99if` 可逃逸。这正是首轮指出的跨对象窗口问题。
3. integration 的 `REASON-ALL` 只精确匹配 exclusion 原因文本，没有全局禁止 `.c99if`。实现若“正确打印 excluded 原因但仍错误提交 fallback”，该原生用例会通过。resident 的单原因用例能降低产品风险，但不能让此条叠加原因原生测试摆脱假绿。

精确关闭条件：

- C23 PURE pipeline 增加和 C11 相同的 `--implicit-check-not='@pure('`；
- `ADDRESS-OBJECTS` 增加全局 `--implicit-check-not=f.c99if`；
- `REASON-ALL` 增加全局 `--implicit-check-not=c99if`；
- mutation gate 至少再覆盖一个“第一对象错误 fallback 位于第二个 `U f` 之前”或“原因诊断之后错误 fallback”的输入，证明上述窗口实际被关闭；
- 用最多 4 workers 重跑 7 个定向 lit，更新 mechanical 终态；随后重导累计 patch并重做 19 文件 clean apply/byte compare，因为任何测试文件修改都会让当前 M4 证据再次陈旧。

#### 其余终态证据

- `phase_3_lit_review_fix_final1.log`：7/7，4 workers；
- `phase_3_check_clang_regressions_review_final.log`：Index 三项、Modules、PCH 共 5/5；
- `phase_3_diagnostics_review_final/summary.txt`：159/159；
- `phase_3_resident_review_final/summary.txt`：13 表共 284/284；
- `phase_3_mechanical_scan_final5.log`：全部语义/集合/patch 交付 gate PASS，`TOTAL_FAILURES=0`；
- 8 个 DirectoryWatcher 仍有完整 ENOSPC/inotify/VS Code watch 配额证据，ENV 裁决不变；
- review 后产品源码先完成 9-action 增量重建，再执行 7/7、159/159、284/284 和 5/5，没有发现陈旧 clang/c-index-test。

最终裁决：**NO-GO**，仅因 M2-R1 残余 MAJOR。关闭该项并刷新受影响证据后，可由本原发现方做一次轻量只读复核；不要求重跑完整全量 suite。

## 终态对抗复审 2

### Prompt

请对你终态复审 1 唯一开放的 M2-R1 做原发现方轻量复核，只读，不启动构建。修复点：core C23 PURE 已加 --implicit-check-not='@pure('；ADDRESS-OBJECTS 已加 implicit-not，并因 mutation 暴露 CHECK-COUNT-2 中间窗口而进一步拆成两个显式 CHECK、二者之间 NOT；REASON-ALL 已加 implicit-not。docs/test_logs/phase_3_filecheck_mutation_final3.log 正常两项 exit0、对象间/原因后注入两项 exit1、gate PASS；phase_3_lit_review_fix_final2.log 7/7；patch SHA aa7bfbc...fe14b8，phase_3_patch_clean_apply_review_final2.log 19 文件 clean apply/byte compare PASS；mechanical final6 TOTAL_FAILURES=0。请逐项给 RESOLVED/OPEN 与最终 GO/NO-GO，把本轮 prompt + 原始反馈追加到 docs/review/raw/phase_3_adversarial_review.md 后返回摘要。

### Raw Feedback

结论：**GO**。终态复审 1 唯一开放的 M2-R1 已全部关闭；未发现新的 BLOCKER/MAJOR。此前记录的低资源全量日志缺命令/exit sidecar 仍是已知 MINOR，但其测试结果和 ENV 分类不受影响，不阻塞 Phase 3。

#### M2-R1 逐项 disposition

| 残余项 | 裁定 | 文件系统证据 |
|---|---|---|
| C23 PURE 缺全局旧名约束 | **RESOLVED** | `c99-inline-fallback.c` 的 C23 pipeline 现与 C11 一致，使用 `FileCheck --check-prefix=PURE --implicit-check-not='@pure('`；C23 专属路径若在任何位置遗留原名定义、声明或 call 都会失败。 |
| `ADDRESS-OBJECTS` 跨对象窗口 | **RESOLVED** | pipeline 已增加全局 `--implicit-check-not=f.c99if`；检查从 `COUNT-2` 改为两个显式 `ADDRESS-OBJECTS: U f`，二者之间及尾部均有 `ADDRESS-OBJECTS-NOT: f.c99if`。`phase_3_filecheck_mutation_final3.log` 在第一个 `U f` 与第二个 `U f` 之间注入 `W f.c99if`，检查明确非零；正常双对象输入 exit 0。该 mutation 还实证发现并消除了 `CHECK-COUNT-2` 的中间窗口，不是只改文本。 |
| `REASON-ALL` 只检查诊断、不禁止错误 fallback | **RESOLVED** | pipeline 已增加全局 `--implicit-check-not=c99if`。mutation final3 在正确原因诊断后注入 `W f.c99if`，检查明确非零；正常原因输出 exit 0。 |
| M2-R1 总项 | **RESOLVED** | final3 记录 `ADDRESS_GOOD_EXIT=0`、`ADDRESS_MUTATION_EXIT=1`、`REASON_GOOD_EXIT=0`、`REASON_MUTATION_EXIT=1`、`MUTATION_GATE=PASS`。 |

#### 刷新证据 disposition

- **RESOLVED**：`phase_3_lit_review_fix_final2.log` 晚于两份修改后的测试文件，7/7、4 workers。
- **RESOLVED**：累计 patch 已再次重生，当前 SHA-256 为
  `aa7bfbc23537ad9e6fb61c831b850e6f5af17cfe9af39ab19c89c72dccfe14b8`，
  与 `sha256sum` 实况逐字节一致。
- **RESOLVED**：`phase_3_patch_clean_apply_review_final2.log` 记录 R6
  clean apply PASS、19 文件 byte compare PASS、当前 SHA 和 58,660 bytes；
  patch 晚于测试修改，clean-apply 日志晚于 patch。本次只读 reverse
  apply-check exit 0，`git diff --check` exit 0。
- **RESOLVED**：`phase_3_mechanical_scan_final6.log` 已指向 final2 lit、
  final3 mutation、final2 clean-apply，并实时校验 patch SHA；最终
  `TOTAL_FAILURES=0`。

#### 最终证据集合

- 原生 lit：7/7；
- 原 5 个 lazy-deserialization 产品回归：5/5；
- diagnostics：159/159；
- resident：284/284；
- FileCheck mutation：两个正常输入 0、两个针对性注入 1；
- 累计 patch：19 文件 clean apply/byte compare PASS；
- 全量 suite：47,751 项，非产品相关的 8 个 DirectoryWatcher ENOSPC
  维持 `[ENV_BLOCKED] PH3-E1`，没有新增产品失败证据。

最终裁决：**GO**。Phase 3 对抗/测试 gate 可关闭。后续 manifest、commit、
tag、push 和交付聚合仍由主代理及交付审查 gate 按既定纪律收口；本结论不替代
那些流程项。
