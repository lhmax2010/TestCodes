#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
RPM_ROOT="${1:?usage: run_rpm_help_and_dual_target.sh RPM_ROOT WORK_DIR}"
WORK="${2:?usage: run_rpm_help_and_dual_target.sh RPM_ROOT WORK_DIR}"
WRAPPER="$ROOT/tests/phase4/rpm-clang-wrapper.sh"
SOURCE="$ROOT/tests/phase4/rpm-smoke.c"
READELF="$RPM_ROOT/usr/bin/llvm-readelf"

if [[ -e "$WORK" ]]; then
  printf 'refusing to reuse work directory: %s\n' "$WORK" >&2
  exit 73
fi
mkdir -p "$WORK"

run_clang() {
  local target=$1
  shift
  {
    printf 'COMMAND=RPM_CLANG_ROOT=%q RPM_CLANG_TARGET=%q %q' \
      "$RPM_ROOT" "$target" "$WRAPPER"
    printf ' %q' "$@"
    printf '\n'
  } >&2
  RPM_CLANG_ROOT="$RPM_ROOT" RPM_CLANG_TARGET="$target" "$WRAPPER" "$@"
}

printf '%s\n' 'PHASE4_RPM_HELP_AND_DUAL_TARGET_REPLAY'
printf 'RPM_CLANG_SHA256=%s\n' \
  "$(sha256sum "$RPM_ROOT/usr/bin/clang" | cut -d' ' -f1)"

run_clang x86_64-linux-gnu --help >"$WORK/driver-help.txt"
rg -m 1 -- '^-fc99-inline-fallback|  -fc99-inline-fallback' \
  "$WORK/driver-help.txt"
printf '%s\n' 'DRIVER_HELP_OPTION=PASS'

run_clang x86_64-linux-gnu -cc1 --help >"$WORK/cc1-help.txt"
rg -m 1 -- '^-fc99-inline-fallback|  -fc99-inline-fallback' \
  "$WORK/cc1-help.txt"
printf '%s\n' 'CC1_HELP_OPTION=PASS'

run_clang armv7l-linux-gnueabihf \
  -std=c99 -O0 -ffreestanding -fc99-inline-fallback \
  -c "$SOURCE" -o "$WORK/armv7l.o"
printf 'COMMAND=%q -h -s %q\n' "$READELF" "$WORK/armv7l.o"
"$READELF" -h -s "$WORK/armv7l.o" >"$WORK/armv7l.readelf"
rg -q 'Machine:[[:space:]]+ARM$' "$WORK/armv7l.readelf"
rg -q 'FUNC[[:space:]]+WEAK[[:space:]]+HIDDEN[[:space:]]+[0-9]+[[:space:]]+f\.c99if$' \
  "$WORK/armv7l.readelf"
rg 'Machine:|FUNC[[:space:]]+WEAK[[:space:]]+HIDDEN.*f\.c99if$' \
  "$WORK/armv7l.readelf"
printf 'COMMAND=%q --section-groups %q\n' "$READELF" "$WORK/armv7l.o"
"$READELF" --section-groups "$WORK/armv7l.o" >"$WORK/armv7l.groups"
rg -q 'COMDAT group section .+\[f\.c99if\] contains' "$WORK/armv7l.groups"
rg 'COMDAT group section .+\[f\.c99if\] contains' "$WORK/armv7l.groups"
printf '%s\n' 'ARMV7L_TARGET_OBJECT=PASS'
printf '%s\n' 'ARMV7L_COMDAT_GROUP=PASS'

run_clang aarch64-linux-gnu \
  -std=c99 -O0 -ffreestanding -fc99-inline-fallback \
  -c "$SOURCE" -o "$WORK/aarch64.o"
printf 'COMMAND=%q -h -s %q\n' "$READELF" "$WORK/aarch64.o"
"$READELF" -h -s "$WORK/aarch64.o" >"$WORK/aarch64.readelf"
rg -q 'Machine:[[:space:]]+AArch64$' "$WORK/aarch64.readelf"
rg -q 'FUNC[[:space:]]+WEAK[[:space:]]+HIDDEN[[:space:]]+[0-9]+[[:space:]]+f\.c99if$' \
  "$WORK/aarch64.readelf"
rg 'Machine:|FUNC[[:space:]]+WEAK[[:space:]]+HIDDEN.*f\.c99if$' \
  "$WORK/aarch64.readelf"
printf 'COMMAND=%q --section-groups %q\n' "$READELF" "$WORK/aarch64.o"
"$READELF" --section-groups "$WORK/aarch64.o" >"$WORK/aarch64.groups"
rg -q 'COMDAT group section .+\[f\.c99if\] contains' "$WORK/aarch64.groups"
rg 'COMDAT group section .+\[f\.c99if\] contains' "$WORK/aarch64.groups"
printf '%s\n' 'AARCH64_TARGET_OBJECT=PASS'
printf '%s\n' 'AARCH64_COMDAT_GROUP=PASS'
printf '%s\n' 'DUAL_TARGET_EXIT=0'
