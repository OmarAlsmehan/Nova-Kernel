#!/usr/bin/env bash
# AnyKernel3 packaging: drop Image / dtb / dtbo into an AnyKernel3 tree and zip it.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

banner "AnyKernel3 packaging"
require_vars KERNEL_NAME AK3_REPO DTB_NAME OUT_DIR ZIP_PATH

BOOT_DIR="$OUT_DIR/arch/arm64/boot"
require_files "$BOOT_DIR/Image" "$BOOT_DIR/dts/vendor/qcom/$DTB_NAME" "$BOOT_DIR/dtbo.img"

AK3_DIR="$RUNNER_TEMP/${KERNEL_NAME}-AnyKernel3"
rm -rf "$AK3_DIR"
git clone --depth=1 "$AK3_REPO" "$AK3_DIR"

cp "$BOOT_DIR/Image" "$AK3_DIR/Image"
cp "$BOOT_DIR/dts/vendor/qcom/$DTB_NAME" "$AK3_DIR/dtb"
cp "$BOOT_DIR/dtbo.img" "$AK3_DIR/dtbo.img"

(
  cd "$AK3_DIR"
  zip -r -9 "$ZIP_PATH" . -x '.git' -x '.git/*' -x '*/.git/*'
)

log_ok "AnyKernel3 package created"
