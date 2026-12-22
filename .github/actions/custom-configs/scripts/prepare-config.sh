#!/usr/bin/env bash
# Prepare the output directory and generate the defconfig.
set -euo pipefail
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/log.sh"
cd "$GITHUB_WORKSPACE"

: "${DEFCONFIG:?DEFCONFIG is required}"
: "${OUT_DIR:?OUT_DIR is required}"

export ARCH=arm64
export BRANCH="android11"
export KMI_GENERATION=2
export LLVM=1
export DEPMOD=depmod
export KCFLAGS="${KCFLAGS:-} -D__ANDROID_COMMON_KERNEL__"
export INSTALL_MOD_STRIP=1

{
  echo "ARCH=$ARCH"
  echo "BRANCH=$BRANCH"
  echo "KMI_GENERATION=$KMI_GENERATION"
  echo "LLVM=$LLVM"
  echo "DEPMOD=$DEPMOD"
  echo "KCFLAGS=$KCFLAGS"
  echo "INSTALL_MOD_STRIP=$INSTALL_MOD_STRIP"
} >> "$GITHUB_ENV"

COMREV="$(git rev-parse --short HEAD)"
echo "LOCALVERSION=-${KERNEL_NAME}-${BRANCH}-${KMI_GENERATION}-${COMREV}-${VARIANT}" >> "$GITHUB_ENV"

log_header "Kernel configuration"
log_kv "Defconfig" "$DEFCONFIG"

rm -rf "$OUT_DIR" && mkdir -p "$OUT_DIR"
make -j"$(nproc)" -C "$GITHUB_WORKSPACE" O="$OUT_DIR" "$DEFCONFIG"
