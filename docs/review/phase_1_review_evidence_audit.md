# Phase 1 证据真实性抽查报告（evidence authenticity audit）

- 审计时间：2026-08-04（重跑复核在工作区外 /tmp 进行，未触碰 tests/ 任何文件）
- 审计人：证据真实性抽查 subagent（评审分工 #4）
- 审计对象：tests/results/ 下 17 个套件 + t21-scan 的全部断言（声明清单见任务书）
- 审计规则：只认文件系统实况与原始输出；所有结论给出可复核路径与命令

## 0. 总结论

- **BLOCKER：0 个。MAJOR：0 个。**
- 305/305 个 CSV 断言格全部通过独立复核（机械化全量复算，非抽样）：每一格的判定列均由同行证据文件重新计算得出并与 CSV 一致；运行态列（runtime_exit）全部由我重新执行产物核验。
- 10 格编译器重跑核验全部吻合（含 1 格全链路 编译→ar→lld→运行）。
- 5 处负向检查（negative grep + `|| true` 等）经故障注入证明 fail 路径可达，**未发现 vacuous pass**。
- 冻结期望 diff 复核：17 个可比 CSV 中 15 个与 docs/llvm_optimize_docs/verification/r7/artifacts/ 同名文件逐字节一致（亲自 cmp）；2 个存在差异但差异值已核实为宿主/架构真实产物（见 §5，定级 Observation）。
- 时间戳：tests/results 全部 3083 个文件 mtime 集中于 2026-07-27 14:31–14:52（执行窗口内），无旧物复用迹象。

## 1. 覆盖表（套件 × 格数 × 结论）

| 套件 | CSV 格数 | 复核方式 | 结论 |
|---|---|---|---|
| r4-address-matrix | 44 pass | 全量：3 对象编译日志/存在性、f.c99if/bare-f 证据扫描（sym/reloc/groups/strings/nm/ll）、exe 符号计数、`.exit` 退出码（a=15/b=7/d=33）、c 格 undefined-f 链接失败日志、b 格 .so dynsym | 44/44 一致 |
| r4-warning-matrix | 62 pass | 全量：由 .log/.sym 重算 inventory/audit/excluded/reason/c99if 五列 | 62/62 一致 |
| r5-unevaluated-matrix | 16 pass | 全量重算 c99if_defs/original_und/audit/excluded；warning_equivalence 双编译器 cmp + sha256 重验 | 16/16 一致；字节等同属实 |
| r7-vla-matrix | 48 pass + 16 pass | 全量：symbols.txt 计数、evidence.s 绑定正则、**48 个 exe 全部重新执行**比对 runtime_exit | 64/64 一致 |
| r7-baseline-differences | 4 record | 全量：符号/反汇编绑定/诊断/重跑 exe 退出码 | 4/4 一致 |
| r4-attribute-matrix | 13 pass + 1 fail | 全量：baseline.o vs r4.o 逐一 cmp、r4.sym 负向 grep、r4.log 排除告警正向 grep；pragma_visibility hidden-COMDAT 行、pragma_weak AST WeakAttr、comdat_identity.diff 空文件 | 14/14 一致；已知 fail 行属实（见 §4） |
| r5-reason-matrix | 6 pass | 全量：log 中 `excluded: <reason_set>` 正向 grep、ir 中 c99if 计数、native 诊断正则 | 6/6 一致 |
| r4-gcc-reference-accounting | 4 pass | 全量：sym 的 f.c99if/UND f、log 的 address-taken 告警 | 4/4 一致 |
| r5-linkage-lto | 8 pass | 全量：tiny.O0.ll 的 linkonce_odr hidden + comdat 行、4 格 -S 产物零 c99if、3 格 divergent exe 重跑 + 符号计数 | 8/8 一致 |
| r5-release-matrix | 8 pass | 全量：.ll 的 define/declare 计数、call @*.c99if 目标、log 诊断计数 | 8/8 一致 |
| r7-release-finalization | 12 pass | 全量：IR/obj 双侧 c99if 计数、orig refs、反汇编重定位行、annotations/covrec 元数据、诊断计数 | 12/12 一致 |
| r5-gnu-inline-fortify | 6 pass | 全量：ir 中 c99if/fortify 符号重计数、log 诊断计数 | 6/6 一致 |
| r7-t16c-linker-warnings | 4 pass | 全量：link.log 诊断计数、symbols/disasm、**4 个 exe 重跑** | 4/4 一致 |
| r5-inline-parity | 6 pass | 全量：remarks 重规范化后 diff 重算 decision_diff、size -A 重算 .text、c99if_on 重计数 | 6/6 一致（off/on 零差异属实） |
| r7-targeted | 33 pass + 4 record | 全量 37 格按 9 类逐一复核（符号/重定位/反汇编/诊断/12 个 exe 重跑/asm_collision 无 .o 且无 f.c99if.1/sizeof_warning cmp 字节等同/main 双态 record 行） | 37/37 一致 |
| r7-r5-resident-regressions | 10 pass | 全部 10 行：日志存在性 + r4-attribute 已知 fail 簿记（恰好 1 个 ,fail, 行且为 gcc,weak_attr）+ mtime 级联佐证 | 10/10 一致（见 §6 观察 O2） |
| t21-scan | inventory 236 / baseline 0 | 重数 TSV 数据行（236/0）；抽样 6 行对原物重跑 readelf 全部命中；readelf-errors/find-errors 全空 | 一致 |

合计 305 格全量复核（100%，覆盖目标 ≥30% 且每套件 ≥3 格均满足并远超）。

## 2. 编译器重跑核验（方法 2，10 格）

重跑输出一律落 /tmp（工作区只读）。编译器：build/llvm-r6/bin/clang（clang-21）、build/gcc-r6/install/bin/gcc，经 tests/wrappers/{clang,gcc}.sh。

| # | 格 | 重跑结果 |
|---|---|---|
| 1 | r4-warning-matrix gcc.pure_call.referenced.fW | audit 告警 1 行、f.c99if FUNC 1 个，与 CSV 一致；告警文本与归档日志逐字一致（仅路径前缀因调用方式不同） |
| 2 | r4-warning-matrix clang.address_taken.unreferenced.W | 重跑日志为空，inventory/audit/excluded/c99if 全 0，与 CSV `0,0,0,none,0` 一致 |
| 3 | r5-unevaluated clang.sizeof_address | c99if_defs=1、UND f=0、audit=1，一致 |
| 4 | r5-unevaluated gcc.runtime_address | c99if=0、UND f=1、excluded=1、reason=address-taken，一致 |
| 5 | r4-gcc-reference-accounting global_initializer | fallback=no、external=yes(UND f=1)、warning=yes，一致 |
| 6 | r7-vla-matrix gcc.sizeof_fixed.O2.nonlto 全链路 | 重编译+链接（-Wl,-u,f.c99if）+运行：c99if=1、f=0、asm 绑定 c99if、退出 0，一致 |
| 7 | r5-release-matrix late_candidate_user.O2 | IR c99if defs=2、orig decls=0、诊断 2 行；用绝对路径重跑产物与归档 .ll **逐字节一致**（相对路径仅差 source_filename 行） |
| 8 | r4-attribute-matrix clang.visibility_protected | 重跑 baseline 与 r4 两产物 cmp 字节等同、excluded: visibility 告警在场；重跑 r4.o 与归档 r4.o 亦逐字节一致 |
| 9 | r5-inline-parity extendsfdf2.O2 | off/on inline 各 8、decision_diff=0、.text 129/129、c99if_on=0，一致 |
| 10 | r7-t16c gcc-archive+clang-main+lld 全链路 | 重编译+ar+lld+运行：链接零诊断、f.c99if 符号 1、disasm 含 `<f.c99if>`、退出 0，一致 |

## 3. vacuous-pass 侦测（5 处，故障注入实证）

runner 中 `|| true` 多为两类安全惯用法：计数式 `(grep -cE … || true)`（grep 零命中退出 1 但已打印 0）与负向检查 `grep -q … && var=fail || true`（命中才置 fail，未命中靠 `|| true` 防 set -e 误杀）。抽 5 处注入故障验证 fail 路径真实可达：

| # | 位置 | 注入实验 | 结论 |
|---|---|---|---|
| V1 | tests/runners/run_r7_targeted_assertions.sh:143（重定位负向 grep） | 构造含 `R_X86_64_32  f` 行尾的假 reloc → grep 命中 → reloc=fail 会被置位；f.c99if 行同样命中 | 活 |
| V2 | 同文件 :277-278（awk END exit 检查） | $NF=f 注入 → awk 退出 0 → reloc=fail；干净输入不误报 | 活 |
| V3 | run_r7_t16c_linker_warnings.sh:89-94+:110（链接诊断零计数断言） | 注入 `warning: symbol f.c99if …` → 计数=1 → negative_evidence=fail；空日志计数 0 | 活 |
| V4 | run_r4_attribute_matrix.sh:90-92/123-125（cmp+负向 grep+正向 grep 三联） | 无需注入：gcc,weak_attr 真实记录了 fail 行（fail 路径在生产中被实际走过）；且 pass 依赖正向他证 grep，grep 空转方向为 fail 而非 pass | 活（生产实证） |
| V5 | run_r5_inline_parity.sh:56-64（decision_diff/text_delta 零差异断言） | 构造不同 remarks → decision_diff=2 → fail 分支可达；且 pipefail 下 diff 出差异会令 runner 中止（退出非 0），meta-runner 记 fail，方向保守 | 活 |

补充推演（未注入但逻辑安全）：run_r4_warning_matrix.sh:187、run_r5_unevaluated_matrix.sh:134 的 `grep && reason=X || true` 若 grep 永不命中，reason 停留 none，反而触发 fail（安全方向）；run_r7_vla_matrix.sh:99-105 asm_binding 默认 missing，证据文件为空时判定 fail；各套件末尾 `grep -qE ',fail,' … && exit 1` 总闸门存在且 r4-attribute 的 fail 行确实使该 runner 退出非 0（meta-runner 日志簿记证实）。

## 4. 冻结已知 fail 行真实性（r4-attribute-matrix gcc,weak_attr）

声明"13 pass + 1 冻结已知 fail"——该 fail 行不是摆设：

- tests/results/r4-attribute-matrix/assertions.csv:6 为 `gcc,weak_attr,fail,weak source did not preserve baseline shape`；
- 复核其三联条件：gcc.weak_attr.baseline.o vs gcc.weak_attr.r4.o **不**字节等同、r4.sym 中**存在** f.c99if、r4.log 中**无** `excluded: weak`——fail 判定有真实证据；
- 其余 13 行的 pass 条件（cmp 等同 + 无 c99if + 有排除告警 / pragma_visibility 的 hidden-COMDAT+group / AST WeakAttr / comdat identity diff 为空）逐行复核成立；
- meta-runner 对该套件的特判簿记（恰好 1 个 fail 行且匹配 `^gcc,weak_attr,fail,`）复核为真。

## 5. 冻结期望 diff 复核（docs/llvm_optimize_docs/verification/r7/artifacts/）

对 16 个套件目录的同名 CSV 逐一 cmp（我亲自执行，非转述）：

- **15 个逐字节一致**：r4-address-matrix、r4-attribute-matrix、r4-gcc-reference-accounting、r4-warning-matrix(matrix.csv)、r5-inline-parity、r5-linkage-lto、r5-reason-matrix、r5-release-matrix、r5-unevaluated-matrix、r7-baseline-differences、r7-r5-resident-regressions、r7-release-finalization、r7-t16c-linker-warnings、r7-targeted、r7-vla-matrix(semantic-16.csv)。
- **2 个存在差异**（均非状态列，阈值语义不变）：
  - r5-gnu-inline-fortify/assertions.csv 第 7 行：冻结 `clang,fortify,pass,0,0,1,ok` → 实测 `…,2,ok`。实测 clang.fortify.ir 中确为 2 个唯一 fortify 符号（__memcpy_chk、__sprintf_chk；冻结 ARM sysroot 环境为 1）。该列为信息列，runner 断言只门控 c99if_count/fallback_diagnostics。live 值与 live 证据一致。
  - r7-vla-matrix/assertions.csv 第 15/21 行：gcc sizeof_fixed/typeof_fixed O0 lto 的 c99if_symbols 冻结=2 → 实测=1。冻结 ARM exe 符号表含 `LOCAL FUNC f.c99if` + `UND f.c99if` 两行（见冻结 gcc.sizeof_fixed.O0.lto.symbols.txt:8,13），live x86_64 exe 仅 1 行 `GLOBAL HIDDEN FUNC f.c99if`；runner 阈值为 `-ge 1`，pass 语义保持。live 值经我全量重算与 live symbols.txt 一致。

定级：**Observation（不构成 BLOCKER/MAJOR）**。任务书转述的声明为"多套件逐字节一致"——该表述为真（15/17）。若任何执行者声称"全部套件"与冻结逐字节一致，则不成立（上述 2 套件为反例）；我在 docs/ 内未检索到该强表述的文字记录（docs/checkpoints.md 为空文件），故不升级为 MAJOR，仅留此精确差异清单备查。

## 6. 其他观察（非阻断）

- O1（信息）：r7-r5-resident-regressions 的 10 个套件日志全部 0 字节——runner 成功路径本就无输出，空日志与 exit 0 自洽；且 mtime 级联佐证真实重跑：每个套件产物 mtime 恰好落在 meta-runner 对应日志写入窗口内（如 r5-inline-parity 产物 14:52:30.091–.517，其 meta 日志 14:52:30.519；r4-address-matrix 产物 14:52:31.661–35.469，日志 14:52:35.470）。空日志单独证据力弱，但级联时间戳排除了"未跑直接写 pass"。
- O2（信息）：run_r5_inline_parity.sh 在 set -e+pipefail 下，remarks 若出现差异，diff 退出 1 会使 runner 中止而非记录 fail 行——方向仍是 fail-safe（meta-runner 将非零退出记为 fail），非 vacuous。
- O3（信息）：r4-warning-matrix 全部 unreferenced 行（含 clang.address_taken.unreferenced.W）归档日志为空属预期（未引用无告警），CSV 计数全 0，重跑复现。

## 7. 复核命令索引（可重放）

- 全量格复核：按各套件 CSV 列定义从证据文件重算（readelf -sW/-rW、grep -cE/-oE、awk 符号计数、cmp、sha256sum、size -A、objdump -dr、直接执行 exe 取 $?）。
- 重跑：`tests/wrappers/{clang,gcc}.sh` 加 runner 同参数编译至 /tmp，比对符号表/日志/IR/字节。
- 冻结 diff：`cmp docs/llvm_optimize_docs/verification/r7/artifacts/<suite>/<csv> tests/results/<suite>/<csv>`。
- 时间戳：`find tests/results -type f -printf '%T+\n'`（全部 3083 文件 ∈ 2026-07-27 14 时）。
- 故障注入：/tmp 合成输入喂给 runner 原样 grep/awk 表达式，观察 fail 置位。

## 8. 审计边界

- 我核验的是"证据支持判定"，不重新论证判定本身的语义正确性（如 address-taken 排除是否符合 spec 归 spec 符合度评审）。
- r7-pref-fix-probes 无 assertions.csv、不在声明清单内，未纳入格数统计。
- t21-scan 的 236 符号做了 6 行抽样原物重验（非全量 236 行重跑 readelf）；目录计数与错误日志为全量核验。
