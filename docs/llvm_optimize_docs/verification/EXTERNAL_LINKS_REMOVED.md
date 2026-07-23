# External Symlinks Removed During Packaging

The R5 artifact directory contained three absolute symlinks to tools installed
outside the workspace:

```text
r5/artifacts/r5-gcc-binutils/as -> /home/linhao/GBS-ROOT-TOOLCHAIN-GCC-R4-20260714/local/BUILD-ROOTS/scratch.x86_64.0/usr/bin/armv7l-tizen-linux-gnueabi-as
r5/artifacts/r5-gcc-binutils/ld -> /home/linhao/GBS-ROOT-TOOLCHAIN-GCC-R4-20260714/local/BUILD-ROOTS/scratch.x86_64.0/usr/bin/armv7l-tizen-linux-gnueabi-ld
r5/artifacts/r5-gcc-binutils/nm -> /home/linhao/GBS-ROOT-TOOLCHAIN-GCC-R4-20260714/local/BUILD-ROOTS/scratch.x86_64.0/usr/bin/armv7l-tizen-linux-gnueabi-nm
```

They were removed from staging because they would resolve outside an unpacked
bundle and therefore violate the self-contained package requirement. The
original R5 result directory was not changed. Offline toolchain dependencies
remain available through `../operation-package/`.

