#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
DEFAULT_WORKSPACE=$(realpath "$SCRIPT_DIR/../../..")
WORKSPACE=${1:-$DEFAULT_WORKSPACE}
OUTPUT=${2:-$WORKSPACE/GBS-R6-MANUAL}

GCC_SOURCE=$WORKSPACE/gcc
LLVM_SOURCE=$WORKSPACE/llvm
GCC_CONF=$WORKSPACE/gbs.conf
LLVM_CONF=$WORKSPACE/gbs_llvm.conf
GCC_WORK=$OUTPUT/worktrees/gcc-r6-gbs-package
LLVM_WORK=$OUTPUT/worktrees/llvm-r6-gbs-package
GCC_ROOT=$OUTPUT/buildroots/gcc
LLVM_ROOT=$OUTPUT/buildroots/llvm
DEPS=$OUTPUT/dependency-stage
LOGS=$OUTPUT/logs

for command_name in git gbs tar sha256sum; do
  command -v "$command_name" >/dev/null
done
for required in "$GCC_SOURCE/.git" "$LLVM_SOURCE/.git" "$GCC_CONF" \
                "$LLVM_CONF" "$SCRIPT_DIR/r6-offline-dependencies-x86_64.tar"; do
  test -e "$required"
done

if [[ -e "$OUTPUT" ]]; then
  printf 'Refusing to reuse existing output directory: %s\n' "$OUTPUT" >&2
  exit 1
fi

mkdir -p "$OUTPUT/worktrees" "$OUTPUT/buildroots" "$DEPS" "$LOGS"
git clone --shared --branch tizen_10.0_base "$GCC_SOURCE" "$GCC_WORK"
git clone --shared --branch tizen_base "$LLVM_SOURCE" "$LLVM_WORK"
git -C "$GCC_WORK" apply --index "$SCRIPT_DIR/patches/gcc-r6-gbs-packaging.patch"
git -C "$LLVM_WORK" apply --index "$SCRIPT_DIR/patches/llvm-r6-gbs-packaging.patch"

tar -xf "$SCRIPT_DIR/r6-offline-dependencies-x86_64.tar" -C "$DEPS"
mkdir -p "$GCC_ROOT/local/cache" "$LLVM_ROOT/local/cache"
cp -a "$DEPS/offline-deps/gcc/local/cache/." "$GCC_ROOT/local/cache/"
cp -a "$DEPS/offline-deps/llvm/local/cache/." "$LLVM_ROOT/local/cache/"

printf 'Starting GCC armv7l cross-RPM build. GBS may invoke sudo.\n'
(
  cd "$GCC_WORK"
  gbs -c "$GCC_CONF" build -A x86_64 --include-all --overwrite \
    --spec gcc-armv7l.spec -B "$GCC_ROOT"
) 2>&1 | tee "$LOGS/gcc-armv7l.log"

printf 'Starting GCC aarch64 cross-RPM build. GBS may invoke sudo.\n'
(
  cd "$GCC_WORK"
  gbs -c "$GCC_CONF" build -A x86_64 --include-all --overwrite \
    --spec gcc-aarch64.spec -B "$GCC_ROOT"
) 2>&1 | tee "$LOGS/gcc-aarch64.log"

printf 'Starting LLVM host-RPM build with ARM and AArch64 backends. GBS may invoke sudo.\n'
(
  cd "$LLVM_WORK"
  gbs -c "$LLVM_CONF" build -A x86_64 --include-all --overwrite \
    --spec llvm.spec -B "$LLVM_ROOT"
) 2>&1 | tee "$LOGS/llvm.log"

printf 'Build sequence complete. Results: %s\n' "$OUTPUT"
