#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
R5="$(dirname "$ROOT")/codex-verification-r5-results-20260722"
exec "$ROOT/builds/llvm-r7-build/bin/clang" \
  -resource-dir "$R5/builds/llvm-r5-build-3/lib/clang/21" "$@"
