# R6 GBS RPM operation package

This directory is the handoff package for the R6 GCC and Clang fixes.
All paths in the command examples are local paths on the development host.

## Contents

- `sources/gcc-armv7l-14.2.0-0`: verified `gbs build --export-only` output.
- `sources/gcc-aarch64-14.2.0-0`: verified `gbs build --export-only` output.
- `sources/llvm-21.1.1-1`: verified LLVM export output.
- `patches/*-r6-full.patch`: complete source patches.
- `patches/*-r5-to-r6.patch`: R5-to-R6 incremental source patches.
- `patches/*-r6-gbs-packaging.patch`: spec wiring plus the corresponding
  full patch, suitable for `git apply --index` in a clean package clone.
- `r6-offline-dependencies-x86_64.tar`: GCC and LLVM GBS cache trees.
- `offline-deps-extra/binutils-aarch64-2.43-2.1.x86_64.rpm`: loose copy of
  the aarch64-only dependency also embedded in the cache archive.
- `PAYLOAD_SHA256SUMS`: hashes for exported sources, patches, and the offline
  dependency archive.
- `DEPENDENCY_RPMS_SHA256SUMS`: hashes for every RPM inside the dependency
  archive.
- `FILELIST.txt`: relative path and byte size inventory for the handoff.
- `verify-delivery.sh`: payload, embedded-patch, and patch dry-run checks.
- `run-manual-gbs-build.sh`: complete development-host build sequence.

## Architecture model

`gcc-armv7l.spec` and `gcc-aarch64.spec` build cross compilers that run on the
x86_64 development host. Therefore both GCC commands intentionally use
`-A x86_64`; the selected spec determines the compiler target. The LLVM RPM
is also an x86_64 host compiler and contains both ARM and AArch64 backends, so
it is built once from `llvm.spec`.

## Verify the handoff

```bash
cd llvm_optimize_docs/codex-verification-r6-results-20260722/operation-package
./verify-delivery.sh
```

Set `FULL_DEPENDENCY_CHECK=1` to extract the 1.2 GB dependency archive and
validate every RPM individually in addition to the archive hash.

## Build on the development host

The helper creates independent Git clones because GBS 2.0.6's `depanneur`
scanner requires `.git` to be a directory and does not recognize Git
worktrees whose `.git` is a pointer file.

```bash
./run-manual-gbs-build.sh /home/linhao/Toolchain/development/MLGO \
  /home/linhao/Toolchain/development/MLGO/GBS-R6-MANUAL
```

The script performs, in order:

1. Isolated GCC and LLVM package clones.
2. Application of the verified packaging patches.
3. Restoration of the offline GBS caches, including
   `binutils-aarch64-2.43-2.1.x86_64.rpm`.
4. GCC armv7l cross-RPM build with `gbs.conf`.
5. GCC aarch64 cross-RPM build with `gbs.conf`.
6. LLVM host-RPM build with `gbs_llvm.conf`.

The final three commands initialize GBS chroots and can invoke `sudo`. They
were intentionally not run in the verification environment. The nonprivileged
`--export-only` form of all three commands was run successfully.

## Verified export commands

The following command shapes completed in this workspace using independent
package clones:

```bash
gbs -c "$WS/gbs.conf" build -A x86_64 --include-all --overwrite \
  --export-only --spec gcc-armv7l.spec -B "$OUT/gbs-gcc-armv7l-root"

gbs -c "$WS/gbs.conf" build -A x86_64 --include-all --overwrite \
  --export-only --spec gcc-aarch64.spec -B "$OUT/gbs-gcc-aarch64-root"

gbs -c "$WS/gbs_llvm.conf" build -A x86_64 --include-all --overwrite \
  --export-only --spec llvm.spec -B "$OUT/gbs-llvm-root"
```

Run each command from its corresponding independent package clone.
