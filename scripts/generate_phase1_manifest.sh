#!/usr/bin/env bash
set -euo pipefail
WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
OUT="$WS/docs/manifests/phase_1_manifest.txt"
{
  echo "# Phase 1 Manifest"
  echo "generated: $(date -Iseconds)"
  echo ""
  echo "## Baseline hashes"
  echo "LLVM HEAD: $(cd $WS/llvm && git rev-parse HEAD)"
  echo "GCC HEAD:  $(cd $WS/gcc  && git rev-parse HEAD)"
  echo ""
  echo "## Patch files"
  (cd $WS && sha256sum patches/Kimi-clang-phase1.patch patches/Kimi-gcc-phase1.patch)
  echo ""
  echo "## Code review records"
  find $WS/docs/review -maxdepth 1 -type f -name 'phase_1_review_*.md' -o -name 'design_review_phase_1.md' | sort
  echo ""
  echo "## Dev memory / design changes"
  find $WS/docs/dev_memory -maxdepth 1 -type f -name '*.md' | sort
  find $WS/docs/design_changes -maxdepth 1 -type f -name '*.md' | sort
  echo ""
  echo "## P4 scan"
  echo "$WS/docs/manifests/phase_1_p4_scan.txt"
  echo ""
  echo "## Test runners (this phase)"
  find $WS/tests/runners -maxdepth 1 -type f -name '*.sh' | sort
  echo ""
  echo "## Test assertions (key evidence)"
  find $WS/tests/results -maxdepth 2 -type f \( -name 'assertions.csv' -o -name 'matrix.csv' -o -name 'adversarial.csv' \) | sort
  echo ""
  echo "## Test commands to reproduce Phase 1 exit criteria"
  echo "bash $WS/tests/runners/run_phase1_additions.sh"
  echo "bash $WS/tests/runners/run_r7_r5_resident_regressions.sh"
  echo ""
  echo "## SHA-256 of all manifest-listed files"
  find $WS/docs/review -maxdepth 1 -type f \( -name 'phase_1_review_*.md' -o -name 'design_review_phase_1.md' \) -print0 | sort -z | xargs -0 sha256sum
  find $WS/docs/dev_memory -maxdepth 1 -type f -name '*.md' -print0 | sort -z | xargs -0 sha256sum
  find $WS/docs/design_changes -maxdepth 1 -type f -name '*.md' -print0 | sort -z | xargs -0 sha256sum
  find $WS/tests/runners -maxdepth 1 -type f -name '*.sh' -print0 | sort -z | xargs -0 sha256sum
  find $WS/tests/results -maxdepth 2 -type f \( -name 'assertions.csv' -o -name 'matrix.csv' -o -name 'adversarial.csv' \) -print0 | sort -z | xargs -0 sha256sum
  sha256sum $WS/docs/manifests/phase_1_p4_scan.txt
} > "$OUT"
echo "Manifest written to $OUT"
