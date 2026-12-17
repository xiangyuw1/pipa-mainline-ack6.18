#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source out-pipa/env.sh

mkdir -p out-pipa/dev
cp arch/arm64/configs/pipa_defconfig out-pipa/dev/.config
scripts/config --file out-pipa/dev/.config \
  -d KSU \
  -e MODULE_SIG_FORCE \
  --set-str EXTRA_FIRMWARE_DIR "out-pipa/firmware-pipa" \
  -e CRYPTO_DEV_QCE \
  -e QCOM_BAM_DMA \
  -e LTO_NONE \
  -d LTO_CLANG_THIN

make O=out-pipa/dev olddefconfig
make O=out-pipa/dev -j"${JOBS:-14}" Image.gz "qcom/$PIPA_DTB" modules

CAM_DIR="$(pwd)/out-pipa/external-drivers/camera"
cat > "$CAM_DIR/cam_generated_h" <<EOF
#define CAMERA_COMPILE_TIME "$(date -u)"
#define CAMERA_COMPILE_BY "$(whoami)"
#define CAMERA_COMPILE_HOST "$(uname -n)"
EOF

make -C "$(pwd)/out-pipa/dev" \
  M="$CAM_DIR" \
  CAMERA_KERNEL_ROOT="$CAM_DIR" \
  KERNEL_ROOT="$(pwd)" \
  CONFIG_ARCH_KONA=y \
  MODNAME=camera \
  -j"${JOBS:-14}" modules

make O=out-pipa/dev -j"${JOBS:-14}" headers
rm -rf out-pipa/ksu-lkm
mkdir -p out-pipa/ksu-lkm
make -C "$(pwd)/out-pipa/dev" \
  M="$(pwd)/drivers/kernelsu" \
  MO="$(pwd)/out-pipa/ksu-lkm" \
  CONFIG_KSU=m \
  KSU_GIT_VERSION_VALID=1 \
  KSU_GIT_VERSION="${KSU_GIT_VERSION:-2450}" \
  KBUILD_MODPOST_WARN=1 \
  -j"${JOBS:-14}" modules

bash out-pipa/package.sh
