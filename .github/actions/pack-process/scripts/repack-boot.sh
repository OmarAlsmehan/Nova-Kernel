#!/usr/bin/env bash
# Usage: repack-boot.sh <dest-dir> <stock-boot.img> <kernel-image>
# Replaces the kernel inside the stock boot.img and writes <dest-dir>/boot.img.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

DEST="${1:?Usage: repack-boot.sh <dest-dir> <stock-boot.img> <kernel-image>}"
IMAGE="${2:?stock boot image is required}"
KERNEL_IMAGE="${3:?kernel image is required}"

cp "$IMAGE" "$DEST/boot.img"
avbtool erase_footer --image "$DEST/boot.img"

TMP="$DEST/.boot-tmp"
rm -rf "$TMP"
mkdir -p "$TMP"
(
  cd "$TMP"
  magiskboot unpack ../boot.img
  cp -f "$KERNEL_IMAGE" kernel
  magiskboot repack ../boot.img boot.img
  mv -f boot.img ../boot.img
)
rm -rf "$TMP"

log_ok "boot.img repacked"
