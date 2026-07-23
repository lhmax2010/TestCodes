#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

cd "$SCRIPT_DIR"
sha256sum -c PAYLOAD_SHA256SUMS

cmp patches/gcc-c99-inline-fallback-r6-full.patch \
  sources/gcc-armv7l-14.2.0-0/gcc-c99-inline-fallback-r6-full.patch
cmp patches/gcc-c99-inline-fallback-r6-full.patch \
  sources/gcc-aarch64-14.2.0-0/gcc-c99-inline-fallback-r6-full.patch
cmp patches/clang-c99-inline-fallback-r6-full.patch \
  sources/llvm-21.1.1-1/clang-c99-inline-fallback-r6-full.patch

mkdir -p "$TMP/gcc" "$TMP/llvm"
tar -xjf sources/gcc-armv7l-14.2.0-0/gcc-14.2.0.tar.bz2 -C "$TMP/gcc" \
  gcc-14.2.0/gcc/c-family/c.opt \
  gcc-14.2.0/gcc/c/c-decl.cc \
  gcc-14.2.0/gcc/c/c-parser.cc \
  gcc-14.2.0/gcc/c/c-tree.h \
  gcc-14.2.0/gcc/c/c-typeck.cc
tar -xzf sources/llvm-21.1.1-1/llvm-21.1.1.tar.gz -C "$TMP/llvm" \
  llvm-21.1.1/clang/include/clang/Basic/DiagnosticGroups.td \
  llvm-21.1.1/clang/include/clang/Basic/DiagnosticSemaKinds.td \
  llvm-21.1.1/clang/include/clang/Basic/LangOptions.def \
  llvm-21.1.1/clang/include/clang/Driver/Options.td \
  llvm-21.1.1/clang/lib/CodeGen/CodeGenModule.cpp \
  llvm-21.1.1/clang/lib/Driver/ToolChains/Clang.cpp
patch --dry-run --batch -p1 \
  -d "$TMP/gcc/gcc-14.2.0" \
  -i "$SCRIPT_DIR/patches/gcc-c99-inline-fallback-r6-full.patch"
patch --dry-run --batch -p1 \
  -d "$TMP/llvm/llvm-21.1.1" \
  -i "$SCRIPT_DIR/patches/clang-c99-inline-fallback-r6-full.patch"

tar -tf r6-offline-dependencies-x86_64.tar | \
  grep -qx 'offline-deps/gcc/local/cache/a1ef8c55250cb542842d7cf555564835/binutils-aarch64-2.43-2.1.x86_64.rpm'
AARCH64_BINUTILS_HASH=$(tar -xOf r6-offline-dependencies-x86_64.tar \
  offline-deps/gcc/local/cache/a1ef8c55250cb542842d7cf555564835/binutils-aarch64-2.43-2.1.x86_64.rpm | \
  sha256sum | cut -d ' ' -f 1)
test "$AARCH64_BINUTILS_HASH" = \
  7249e4a7368fbbffecbc9b0ff47be8cbb639de97e610f3adfb3225f1c7e99a63

if [[ ${FULL_DEPENDENCY_CHECK:-0} == 1 ]]; then
  mkdir -p "$TMP/dependencies"
  tar -xf r6-offline-dependencies-x86_64.tar -C "$TMP/dependencies"
  (
    cd "$TMP/dependencies"
    sha256sum -c "$SCRIPT_DIR/DEPENDENCY_RPMS_SHA256SUMS"
  )
fi

printf 'R6 delivery verification passed.\n'
