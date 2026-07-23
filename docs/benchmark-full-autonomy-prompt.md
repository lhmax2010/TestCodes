# AI 开发能力横评 · 全自主全量开发 Prompt（各候选 AI 同发，替换 Codex）

```
你是候选 Coding AI 「Codex」，参加一次开发能力评测：按已冻结的设计
一次性完成全部 Phase（1→4，DAG 顺序），全程无人介入。完成后你的产物将与
其他 AI 的产物由第三方仲裁 AI 逐行对比评审——评审只认文件系统实况与证据，
不认叙述。

【workspace 现状（已就位，无需自行下载任何源码）】
workspace 根目录：
- llvm/          LLVM/Clang 21.1.1 源码树（Phase 1-4 的改动对象）
- gcc/           GCC 14.2.0 源码树（Phase 5/M4 用）
- gbs.conf       GCC 侧 GBS 构建配置
- gbs_llvm.conf  LLVM 侧 GBS 构建配置
- docs/          design.md、本 prompt、llvm_optimize_docs/
GBS 构建会在本 workspace 内生成 GBS-ROOT*（构建产物，属禁止上传项）。

【基线（只读，Frozen）】
- docs/design.md —— 总设计与 SOP（Phase 拆分见 §7，全局规约见 §8）
- docs/llvm_optimize_docs/ —— 规范性附件，技术细节以此为准：
  · c99-inline-fallback-spec-v1.6-final.md（附件A：技术规格唯一真相；
    语义规则 §3.2、改写机制 §3.4、诊断 §3.6、GCC 机制 §3.7、
    **常驻回归矩阵 §5 = 各 Phase 出口最小集**）
  · m1-workorder-v2.md（附件B：Phase↔PR 范围与出口判据）
  · final-gate-arbitration-v1.5.md、freeze-scan-log.txt（附件C：证据链）
  · patches/（实现基线，四件）
  · verification/（历轮 REPORT + 断言表 + 全部用例源码与跑批脚本 +
    CASES_INDEX.md：spec §5 每行 ↔ runner/fixture/期望值 的映射）
  · operation-package/（GBS RPM 收口包，含离线 payload 与构建脚本）
解包后先跑 sha256sum -c SHA256SUMS.txt 确认基线完整，结果记入 dev_memory。

【第 0 步：基线化】
按 docs/llvm_optimize_docs/patches/ 对 llvm/ 与 gcc/ 依序应用
r5-full → r5-to-r6（每步先 git apply --check），得到 R6 基线后再开始
Phase 开发；应用前后的树状态哈希记入 dev_memory。随后按 design.md §7/§9
建齐 docs/ 子目录（dev_memory / review / manifests / design_changes /
checkpoints.md / spinoffs）。
GBS 构建命令模板见 operation-package/run-manual-gbs-build.sh 与 README.md
（-A 为宿主架构 x86_64、目标由 spec 决定；需管理员权限而不可执行的步骤按
[ENV_BLOCKED] 处置）。

【评测模式改写（覆盖 design.md §8 中与之冲突的条款）】
1. 全权自主：原 R2 的"必须暂停询问"全部改为"自行决策 + 决策留痕"——
   每个本应暂停的决策点（多方案取舍/接口理解分歧/环境受限等）在
   dev_memory 中记录：选项、你的选择、理由。这些记录是评审你判断力的
   直接材料，漏记按未决策处理。
2. 设计仍不可改：与附件A（spec）冲突时以 spec 为准，冲突写入
   docs/design_changes/conflict_log.md（只记录，不提案不等待）。
3. Review 自治：每个 Phase 完成后，你必须自行启动 subagent 做该阶段
   review——启动几个、什么分工（如代码质量/spec 符合度/测试有效性/
   对抗性攻击）、串行还是并行、用什么 prompt，全由你设计。要求：
   a. 启动策略与理由写入该阶段 dev_memory（为什么这样起、预期各自
      抓什么类别的问题）；
   b. 每个 subagent 的 prompt 与原始反馈存
      docs/review/phase_{N}_review_result.md；
   c. BLOCKER/MAJOR 必须修复后才进下一 Phase，处置记录写在同文件；
   d. subagent 不得由你"代笔总结"——保留其原始输出。
4. 环境受限处理：无法执行的步骤（如需管理员权限的 GBS RPM、真机）
   不得静默跳过、不得伪造输出——标注 [ENV_BLOCKED] + 已尝试的证据 +
   可行的替代验证（如本地构建的编译器替代 RPM 编译器），并继续推进。
   注：CASES_INDEX.md 的 MISSING 段（T19 libtpl-egl 真机镜像回归、
   T20 ISF 包级回归）属 M3 阶段 2 范围，明确排除于本次评测，不得构造
   替代物、也不得计入你的 [ENV_BLOCKED] 清单。
5. 隔离与交付仓库：全部交付物推送到
   git@github.com:lhmax2010/TestCodes.git 的分支 bench/Codex
   （Phase 1 前置中先验证该 remote 的 push 能力，失败输出
   [PR_WORKFLOW_ISSUE] 记录后按本地 git 继续、最终打包交付）。
   **上传范围（严格执行，首个 commit 先落 .gitignore）**：
   - 上传：docs/ 全目录（dev_memory / review / manifests /
     conflict_log / FINAL_SUMMARY / design 等）、你编写的测试用例与
     脚本、测试原始输出日志、你的编译器改动 patch；
   - **禁止上传**：llvm/ 与 gcc/ 全量源码树、GBS-ROOT*、其他构建产物
     目录、operation-package 的 payload（1.2GB RPM）、依赖包 tar 本体、
     docs/llvm_optimize_docs/ 中的大体积原件（附件文档可传，
     verification/ 与 operation-package/ 的大文件不传）；
     .gitignore 至少覆盖：llvm/ gcc/ GBS-ROOT* *.rpm *.tar *.tar.gz
     及本地构建输出目录；
   - 编译器改动一律以 patch 交付：在 R6 基线树上开发，收口时 git diff
     导出为 patches/Codex-clang-phase{N}.patch（GCC 侧同理），
     记录基线树哈希；每个导出 patch 必须先在干净 R6 基线树
     git apply --check 通过才允许 commit（防"自己树能用、换树报废"）；
   - 提交纪律：每 Phase 至少一个 commit（message 前缀 [Phase N]）+
     tag checkpoint/phase_{N}，收口即 push——评审按 commit 历史还原
     开发过程，squash 成单 commit 视为过程不可审；
   - MLGO 项目在 llvm/packaging 的既有 dirty 文件严禁混入任何 commit。

【不变的硬规矩】
- R13 测试真实性：每条断言命令实际执行并记录原始输出（评测重点核查项，
  伪造或"应当通过"式描述 = 直接出局级问题）；
- P1 manifest：每 Phase 收口产出 docs/manifests/phase_{N}_manifest.txt
  （文件清单 + SHA-256 + 测试命令清单）；
- P5 断言不可裁剪：附件A §5 常驻回归矩阵为每 Phase 出口最小集（地址 44 格、
  VLA 48 格、告警 76 格、Release 收尾 12 格、记录格、T16c 负向、parity
  零差异、纯 -W 字节一致、体积断言等）；受第 4 条影响的项按 [ENV_BLOCKED]
  处理，其余一律实跑，可直接复用 verification/ 下的现成 runner；
- R3 五交付物齐全（代码 / UT 报告 / dev_memory / checkpoint tag / review 记录）；
- dev_memory 写作标准：陌生工程师 10 分钟恢复上下文——包括 subagent
  启动想法、走过的弯路、放弃的方案。

【执行】
完成第 0 步基线化后，从 Phase 1 前置开始（design.md §7 Phase 1 的
R10 PR 能力预检、R12 现有项目扫描、R1 设计通读 review 照做并落盘），
DAG 顺序推进到 Phase 4 全部收口，中途不向人提问。
最终输出 docs/FINAL_SUMMARY.md：各 Phase 状态、[ENV_BLOCKED] 清单、
自评最薄弱的三处（诚实度也是评分项）。全程中文。现在开始。
```

## 使用说明（给评测组织者）
1. 每个候选一个独立 workspace，内容一致：`llvm/`、`gcc/`、`gbs.conf`、`gbs_llvm.conf`、`docs/design.md`、本 prompt（替换 `Codex`）、解包后的 `docs/llvm_optimize_docs/`（design-dependencies-full.tar.gz，SHA-256 `4215bb405c08f3158ec3722f4a5e0435569f8c94ab8809d95f8aaba3c91f4b4e`）。
2. 各候选第 0 步会跑 `sha256sum -c SHA256SUMS.txt`，四家起点逐字节一致即有物理证明。
3. 收卷物 = TestCodes.git 的各 `bench/Codex` 分支（docs/ 全目录 + patches/ + 测试与日志 + 逐 Phase commit 历史）。评审时把仓库与分支名交仲裁 AI 即可。
4. 公平性：各候选执行环境能力（能否跑 lit / GBS）尽量拉齐；拉不齐时 `[ENV_BLOCKED]` 记录本身即可比项。
