#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GCC="$ROOT/builds/gcc-r5-build-2/gcc/xgcc"
GCC_BUILD="$ROOT/builds/gcc-r5-build-2/gcc"
TOOLS="$ROOT/artifacts/r5-gcc-binutils"
SCRATCH="/home/linhao/GBS-ROOT-TOOLCHAIN-GCC-R4-20260714/local/BUILD-ROOTS/scratch.x86_64.0"

export LD_LIBRARY_PATH="$SCRATCH/usr/lib64:${LD_LIBRARY_PATH:-}"
exec "$GCC" -B"$TOOLS/" -B"$GCC_BUILD/" "$@"
