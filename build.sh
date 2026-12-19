#!/bin/bash
set -euxo pipefail
# Runs inside Android-Kernel-Builder workflow; cwd = this repo clone, sibling ../AnyKernel3, toolchain in PATH
if [ -f .build-done ]; then echo ALREADY_BUILT; exit 0; fi
OUT="${OUT_DIR:-$PWD/out}"
mkdir -p "$OUT/arch/arm64/boot"
if [ ! -d kernel ]; then
  git clone --depth=1 -b Entropy-1.7 https://github.com/bijoyv9/android_kernel_realme_sm8250 kernel
fi
cd kernel
git rev-parse HEAD | tee ../kernel-commit.txt
mkdir -p /tmp/patches
curl -L -o /tmp/patches/01.patch "https://raw.githubusercontent.com/ravindu644/Droidspaces-OSS/main/Documentation/resources/kernel-patches/non-GKI/01.fix_kernel_panic_in_xt_qtaguid.patch"
curl -L -o /tmp/patches/02.patch "https://raw.githubusercontent.com/ravindu644/Droidspaces-OSS/main/Documentation/resources/kernel-patches/non-GKI/02.fix_restore%20cgroup%20file%20prefix%20handling%20.patch"
for p in /tmp/patches/01.patch /tmp/patches/02.patch; do
  echo "== $p"; head -5 "$p"
  patch -p1 --forward < "$p" || echo "PATCH_FAILED $p"
done
export ARCH=arm64 SUBARCH=arm64
clang --version
make O=out ARCH=arm64 CC=clang vendor/kona-perf_defconfig
./scripts/kconfig/merge_config.sh -O out -m out/.config arch/arm64/configs/vendor/oplus.config ../droidspaces.config
make O=out ARCH=arm64 CC=clang olddefconfig
echo "=== KEY CONFIG ==="
grep -E "CONFIG_(PID_NS|IPC_NS|SYSVIPC|POSIX_MQUEUE|DEVTMPFS|USER_NS|CGROUP_PIDS|BRIDGE_NETFILTER|CGROUP_DEVICE|ANDROID_PARANOID_NETWORK|LOCALVERSION=|ARCH_KONA|OPLUS_SM8250_CHARGER)" out/.config || true
cp out/.config ../final.config
make O=out ARCH=arm64 CC=clang LD=ld.lld AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- CLANG_TRIPLE=aarch64-linux-gnu- -j"$(nproc)" Image.gz dtbs 2>&1 | tee ../build.log
ls -lh out/arch/arm64/boot/
cp -v out/arch/arm64/boot/Image.gz "$OUT/arch/arm64/boot/Image.gz"
cp -v out/arch/arm64/boot/Image "$OUT/arch/arm64/boot/Image" || true
# extra files into AnyKernel3 zip / release
if [ -d ../AnyKernel3 ]; then
  cp -v ../final.config ../kernel-commit.txt ../build.log ../AnyKernel3/ || true
  (cd ../AnyKernel3 && sha256sum Image.gz final.config > SHA256SUMS.txt && cat SHA256SUMS.txt) || true
fi
touch ../.build-done
echo BUILD_OK
