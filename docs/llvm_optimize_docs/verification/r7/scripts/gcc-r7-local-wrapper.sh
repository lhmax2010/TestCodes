#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
R5="$(dirname "$ROOT")/codex-verification-r5-results-20260722"
GCC="$ROOT/builds/gcc-r7-compiler/xgcc"
GCC_R7="$ROOT/builds/gcc-r7-compiler"
GCC_BUILD="$R5/builds/gcc-r5-build-2/gcc"
TOOLS="$R5/artifacts/r5-gcc-binutils"
SCRATCH=/home/linhao/GBS-ROOT-TOOLCHAIN-GCC-R4-20260714/local/BUILD-ROOTS/scratch.x86_64.0

export LD_LIBRARY_PATH="$SCRATCH/usr/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec "$GCC" -B"$GCC_R7/" -B"$TOOLS/" -B"$GCC_BUILD/" "$@"
