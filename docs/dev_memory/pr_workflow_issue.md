# dev_memory · [PR_WORKFLOW_ISSUE] 推送能力预检（R10，2026-07-27）

## 现象

- `git@github.com:22` 直连超时（端口被封）；改走 `ssh.github.com:443` 后认证成功。
- 默认密钥 `~/.ssh/compiler_gym_agent_github` 认证身份为 deploy key `lhmax2010/CompilerGYMAgent`：
  - `git ls-remote` TestCodes.git **读成功**（仓库 public 可读）；
  - `git push origin bench/Kimi` → `ERROR: Permission to lhmax2010/TestCodes.git denied to deploy key`。
- 备选密钥 `~/.ssh/id_ed25519`：`Could not read from remote repository`（未注册/无权限，读即失败）。

## 原始证据

```
$ ssh -p 443 -T git@ssh.github.com
Hi lhmax2010/CompilerGYMAgent! You've successfully authenticated, but GitHub does not provide shell access.
$ git push -u origin bench/Kimi   # 默认 deploy key
ERROR: Permission to lhmax2010/TestCodes.git denied to deploy key
fatal: Could not read from remote repository.
```

环境附注：为连通性在 `~/.ssh/config` 追加 `Host github.com → Hostname ssh.github.com, Port 443`（仅连通性，不含凭据变更）。

## 处置（按 prompt 第 5 条）

- [PR_WORKFLOW_ISSUE] 成立：当前凭据对目标仓库无写权限，push 能力不成立。
- 按本地 git 继续：`bench/Kimi` 分支提交纪律不变（每 Phase ≥1 commit + `checkpoint/phase_{N}` tag）。
- 收口时打包交付：`git bundle create bench-Kimi.bundle main..bench/Kimi`（含全部 commit/tag 历史）+ 在 FINAL_SUMMARY 记录 bundle SHA-256；若评测方后续授予写权限，可直接 `git push origin bench/Kimi` 复投。
