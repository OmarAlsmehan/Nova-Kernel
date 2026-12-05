#!/usr/bin/env bash
# GKI packaging: repack boot + vendor_boot with the new kernel, then build
# the flashable recovery zip.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

banner "GKI packaging"
require_vars DTB_NAME PACKAGE_BASE TC_DIR DEVICE_IMAGE OUT_DIR

BOOT_DIR="$OUT_DIR/arch/arm64/boot"
KERNEL_IMAGE="$BOOT_DIR/Image"
DTB="$BOOT_DIR/dts/vendor/qcom/$DTB_NAME"
DTBO_IMG="$BOOT_DIR/dtbo.img"
BOOT_IMG="$TC_DIR/images/$DEVICE_IMAGE/boot.img"
VENDOR_BOOT_IMG="$TC_DIR/images/$DEVICE_IMAGE/vendor_boot.img"

require_files "$KERNEL_IMAGE" "$DTB" "$DTBO_IMG" "$BOOT_IMG" "$VENDOR_BOOT_IMG"

cp "$DTBO_IMG" "$PACKAGE_BASE/dtbo.img"
bash "$SCRIPT_DIR/repack-boot.sh" "$PACKAGE_BASE" "$BOOT_IMG" "$KERNEL_IMAGE"
bash "$SCRIPT_DIR/repack-vendor-boot.sh" "$PACKAGE_BASE" "$VENDOR_BOOT_IMG" "$DTB"
bash "$SCRIPT_DIR/create-zip.sh"
