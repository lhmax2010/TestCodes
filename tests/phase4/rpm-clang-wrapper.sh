#!/usr/bin/env bash
set -euo pipefail

: "${RPM_CLANG_ROOT:?set RPM_CLANG_ROOT to the extracted RPM filesystem}"

target="${RPM_CLANG_TARGET:-x86_64-linux-gnu}"
resource_dir="$RPM_CLANG_ROOT/usr/lib64/clang/21"

export LD_LIBRARY_PATH="$RPM_CLANG_ROOT/usr/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export PATH="$RPM_CLANG_ROOT/usr/bin:$PATH"

for arg in "$@"; do
  if [[ "$arg" == -cc1 ]]; then
    exec "$RPM_CLANG_ROOT/usr/bin/clang" \
      "$@" \
      -triple "$target" \
      -resource-dir "$resource_dir"
  fi
done

exec "$RPM_CLANG_ROOT/usr/bin/clang" \
  "--target=$target" \
  "-resource-dir=$resource_dir" \
  "$@"
