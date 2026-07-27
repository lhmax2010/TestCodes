#!/usr/bin/env bash
# clang wrapper（ ported runners 用）：本机构建的 Clang（含 Phase 开发改动）
set -euo pipefail
WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
exec "$WS/build/llvm-r6/bin/clang" "$@"
