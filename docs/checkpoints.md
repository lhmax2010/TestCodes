# Checkpoints

| Phase | 状态 | 本地 commit | tag | 远端 |
|---|---|---|---|---|
| Bootstrap | 完成 | `ec06675` | n/a | push 被 deploy key 拒绝 |
| Phase 1 | 完成，最终审查 GO | `84fa41d`（另有 evidence commit） | `checkpoint/phase_1` | push exit 128，deploy key 被拒绝 |
| Phase 2 | 完成；规格/对抗 GO，交付缺陷闭环 | `49f91d9`（另有最终 evidence commit） | `checkpoint/phase_2` | 分支/tag push 均 exit 128，deploy key 被拒绝 |
| Phase 3 | 完成，三路最终审查 GO | `13774c6`（source，另有最终 evidence commit） | `checkpoint/phase_3` | 分支/tag push 均 exit 128，SSH port 22 连接超时 |
| Phase 4 | 完成，三路最终 GO；terminal manifest/verify 与 evidence 本地闭环 | `d14b283`（source；另有 terminal evidence commit） | `checkpoint/phase_4` | 分支/tag push 均 exit 128，deploy key 被拒绝 |
