#!/usr/bin/env bash
# gcc wrapper（ported runners 用）：本机构建的 GCC cc1 驱动（含 Phase 开发改动）
set -euo pipefail
WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
exec "$WS/build/gcc-r6/install/bin/gcc" "$@"
